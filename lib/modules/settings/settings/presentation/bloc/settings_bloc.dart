import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/errors/call_lock_codes.dart';
import '../../../../auth/domain/entities/communication_settings.dart';
import '../../../../auth/domain/usecases/get_current_account.dart';
import '../../../../auth/domain/usecases/sign_out.dart';
import '../../../../auth/domain/usecases/watch_session.dart';
import '../../../../notifications/domain/usecases/get_notification_preferences.dart';
import '../../../../notifications/domain/usecases/set_notifications_enabled.dart';
import '../../../../notifications/domain/usecases/set_offline_alerts_enabled.dart';
import '../../../../notifications/domain/usecases/set_promotional_notifications_enabled.dart';
import '../../../../profile/domain/entities/stale_communication_settings.dart';
import '../../../../profile/domain/usecases/get_my_profile.dart';
import '../../../../profile/domain/usecases/set_communication_settings.dart';
import '../../../../profile/domain/usecases/set_presence.dart';
import '../../../../profile/domain/usecases/watch_presence.dart';
import '../../../../profile/domain/usecases/watch_profile_changes.dart';
import 'settings_event.dart';
import 'settings_state.dart';

/// Account settings: the notifications switch, presence and the ways boys
/// may reach her (girls only) and sign out. The switches change at once and
/// go back if the server refuses; the server's answer is what stays. The last
/// way of being reached that is on cannot be turned off.
class SettingsBloc extends Bloc<SettingsEvent, SettingsState> {
  SettingsBloc({
    required GetCurrentAccount getCurrentAccount,
    required GetMyProfile getMyProfile,
    required SetNotificationsEnabled setNotificationsEnabled,
    required SetPromotionalNotificationsEnabled
    setPromotionalNotificationsEnabled,
    required SetOfflineAlertsEnabled setOfflineAlertsEnabled,
    required GetNotificationPreferences getNotificationPreferences,
    required SetPresence setPresence,
    required SetCommunicationSettings setCommunicationSettings,
    required SignOut signOut,
    required WatchAccountChanges watchAccountChanges,
    required WatchProfileChanges watchProfileChanges,
    required WatchPresence watchPresence,
    bool Function()? callInProgress,
    Stream<bool>? callInProgressChanges,
  }) : _getCurrentAccount = getCurrentAccount,
       _getMyProfile = getMyProfile,
       _setNotificationsEnabled = setNotificationsEnabled,
       _setPromotionalNotificationsEnabled = setPromotionalNotificationsEnabled,
       _setOfflineAlertsEnabled = setOfflineAlertsEnabled,
       _getNotificationPreferences = getNotificationPreferences,
       _setPresence = setPresence,
       _setCommunicationSettings = setCommunicationSettings,
       _signOut = signOut,
       _watchAccountChanges = watchAccountChanges,
       _watchProfileChanges = watchProfileChanges,
       _watchPresence = watchPresence,
       _callInProgress = callInProgress ?? _never,
       _callInProgressChanges = callInProgressChanges,
       super(const SettingsInitial()) {
    on<SettingsStarted>(_onStarted);
    on<SettingsRetried>((event, emit) => _load(emit, showLoading: true));
    on<SettingsRefreshRequested>(_onRefresh);
    on<SettingsNotificationsToggled>(_onNotifications);
    on<SettingsPromotionalToggled>(_onPromotional);
    on<SettingsOfflineAlertsToggled>(_onOfflineAlerts);
    on<SettingsPresenceToggled>(_onPresence);
    on<SettingsPresenceApplied>(_onPresenceApplied);
    on<SettingsCommunicationToggled>(_onCommunication);
    on<SettingsCallInProgressChanged>(_onCallInProgress);
    on<SettingsSignOutRequested>(_onSignOut);
  }

  final GetCurrentAccount _getCurrentAccount;
  final GetMyProfile _getMyProfile;
  final SetNotificationsEnabled _setNotificationsEnabled;
  final SetPromotionalNotificationsEnabled _setPromotionalNotificationsEnabled;
  final SetOfflineAlertsEnabled _setOfflineAlertsEnabled;
  final GetNotificationPreferences _getNotificationPreferences;
  final SetPresence _setPresence;
  final SetCommunicationSettings _setCommunicationSettings;
  final SignOut _signOut;
  final WatchAccountChanges _watchAccountChanges;
  final WatchProfileChanges _watchProfileChanges;
  final WatchPresence _watchPresence;
  final bool Function() _callInProgress;
  final Stream<bool>? _callInProgressChanges;

  final _subscriptions = <StreamSubscription<Object?>>[];
  int _generation = 0;
  bool _locked = false;

  static bool _never() => false;

  /// The communication settings the server last reported (loaded, saved or
  /// returned by a stale refusal); sent as `expected` so a stale save never
  /// overwrites newer changes.
  CommunicationSettings? _communicationBaseline;

  Future<void> _onStarted(
    SettingsStarted event,
    Emitter<SettingsState> emit,
  ) async {
    await _cancelSubscriptions();
    _subscriptions.addAll([
      _watchAccountChanges().listen(
        (_) => add(const SettingsRefreshRequested()),
      ),
      _watchProfileChanges().listen(
        (_) => add(const SettingsRefreshRequested()),
      ),
      _watchPresence().listen((online) => add(SettingsPresenceApplied(online))),
      if (_callInProgressChanges != null)
        _callInProgressChanges.listen(
          (inProgress) => add(SettingsCallInProgressChanged(inProgress)),
        ),
    ]);
    _locked = _callInProgress();
    await _load(emit, showLoading: true);
  }

  Future<void> _onRefresh(
    SettingsRefreshRequested event,
    Emitter<SettingsState> emit,
  ) async {
    try {
      await _load(emit, showLoading: state is! SettingsLoaded);
    } finally {
      final done = event.done;
      if (done != null && !done.isCompleted) done.complete();
    }
  }

  Future<void> _cancelSubscriptions() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
  }

  Future<void> _load(
    Emitter<SettingsState> emit, {
    required bool showLoading,
  }) async {
    final generation = ++_generation;
    if (showLoading) emit(const SettingsLoading());
    try {
      final account = await _getCurrentAccount(refresh: true);
      var online = true;
      if (account.isGirl) {
        // The account is fresh; only her presence needs the home details.
        online = (await _getMyProfile(refresh: false)).online;
      }
      // The offers switch is not part of the account; if it cannot be read
      // the page still opens and shows what it showed before (on at first).
      bool? promotional;
      // Hosts only: null when the server does not send it, which hides the row.
      bool? offlineAlerts;
      var offlineAlertsKnown = false;
      try {
        final preferences = await _getNotificationPreferences();
        promotional = preferences.promotionalEnabled;
        offlineAlerts = preferences.offlineAlertsEnabled;
        offlineAlertsKnown = true;
      } on Failure {
        promotional = null;
      }
      if (generation != _generation) return;
      if (account.isGirl) {
        _communicationBaseline =
            account.communication ?? const CommunicationSettings();
      }
      final current = state;
      // A switch with a request in flight keeps the value the member chose.
      final keep = current is SettingsLoaded ? current : null;
      emit(
        SettingsLoaded(
          isGirl: account.isGirl,
          presenceLocked: _locked,
          notificationsEnabled: keep != null && keep.notificationsBusy
              ? keep.notificationsEnabled
              : account.notificationsEnabled,
          promotionalEnabled: keep != null && keep.promotionalBusy
              ? keep.promotionalEnabled
              : promotional ?? keep?.promotionalEnabled ?? true,
          online: keep != null && keep.presenceBusy ? keep.online : online,
          offlineAlertsEnabled: !account.isGirl
              ? null
              : keep != null && keep.offlineAlertsBusy
              ? keep.offlineAlertsEnabled
              : offlineAlertsKnown
              ? offlineAlerts
              : keep?.offlineAlertsEnabled,
          offlineAlertsBusy: keep?.offlineAlertsBusy ?? false,
          communication: keep != null && keep.communicationBusy
              ? keep.communication
              : account.communication ?? const CommunicationSettings(),
          notificationsBusy: keep?.notificationsBusy ?? false,
          promotionalBusy: keep?.promotionalBusy ?? false,
          presenceBusy: keep?.presenceBusy ?? false,
          communicationBusy: keep?.communicationBusy ?? false,
          signingOut: keep?.signingOut ?? false,
        ),
      );
    } on Failure catch (failure) {
      if (generation != _generation) return;
      // A failed background reload keeps the page on screen.
      if (state is! SettingsLoaded) emit(SettingsFailure(failure));
    }
  }

  Future<void> _onNotifications(
    SettingsNotificationsToggled event,
    Emitter<SettingsState> emit,
  ) async {
    final start = state;
    if (start is! SettingsLoaded ||
        start.notificationsBusy ||
        start.signingOut) {
      return;
    }
    emit(
      SettingsLoaded(
        isGirl: start.isGirl,
        presenceLocked: _locked,
        offlineAlertsEnabled: start.offlineAlertsEnabled,
        offlineAlertsBusy: start.offlineAlertsBusy,
        notificationsEnabled: event.enabled,
        promotionalEnabled: start.promotionalEnabled,
        promotionalBusy: start.promotionalBusy,
        online: start.online,
        communication: start.communication,
        notificationsBusy: true,
        presenceBusy: start.presenceBusy,
        communicationBusy: start.communicationBusy,
      ),
    );
    try {
      final saved = await _setNotificationsEnabled(event.enabled);
      final current = state;
      if (current is! SettingsLoaded) return;
      emit(
        SettingsSaved(
          from: SettingsLoaded(
            isGirl: current.isGirl,
            presenceLocked: _locked,
            offlineAlertsEnabled: current.offlineAlertsEnabled,
            offlineAlertsBusy: current.offlineAlertsBusy,
            notificationsEnabled: saved,
            promotionalEnabled: current.promotionalEnabled,
            promotionalBusy: current.promotionalBusy,
            online: current.online,
            communication: current.communication,
            presenceBusy: current.presenceBusy,
            communicationBusy: current.communicationBusy,
            signingOut: current.signingOut,
          ),
          item: SettingsItem.notifications,
        ),
      );
    } on Failure catch (failure) {
      final current = state;
      if (current is! SettingsLoaded) return;
      emit(
        SettingsActionFailed(
          from: SettingsLoaded(
            isGirl: current.isGirl,
            presenceLocked: _locked,
            offlineAlertsEnabled: current.offlineAlertsEnabled,
            offlineAlertsBusy: current.offlineAlertsBusy,
            notificationsEnabled: start.notificationsEnabled,
            promotionalEnabled: current.promotionalEnabled,
            promotionalBusy: current.promotionalBusy,
            online: current.online,
            communication: current.communication,
            presenceBusy: current.presenceBusy,
            communicationBusy: current.communicationBusy,
            signingOut: current.signingOut,
          ),
          action: SettingsItem.notifications,
          failure: failure,
        ),
      );
    }
  }

  Future<void> _onPromotional(
    SettingsPromotionalToggled event,
    Emitter<SettingsState> emit,
  ) async {
    final start = state;
    if (start is! SettingsLoaded || start.promotionalBusy || start.signingOut) {
      return;
    }
    emit(
      SettingsLoaded(
        isGirl: start.isGirl,
        presenceLocked: _locked,
        offlineAlertsEnabled: start.offlineAlertsEnabled,
        offlineAlertsBusy: start.offlineAlertsBusy,
        notificationsEnabled: start.notificationsEnabled,
        promotionalEnabled: event.enabled,
        promotionalBusy: true,
        online: start.online,
        communication: start.communication,
        notificationsBusy: start.notificationsBusy,
        presenceBusy: start.presenceBusy,
        communicationBusy: start.communicationBusy,
      ),
    );
    try {
      final saved = await _setPromotionalNotificationsEnabled(event.enabled);
      final current = state;
      if (current is! SettingsLoaded) return;
      emit(
        SettingsSaved(
          from: SettingsLoaded(
            isGirl: current.isGirl,
            presenceLocked: _locked,
            offlineAlertsEnabled: current.offlineAlertsEnabled,
            offlineAlertsBusy: current.offlineAlertsBusy,
            notificationsEnabled: current.notificationsEnabled,
            promotionalEnabled: saved,
            online: current.online,
            communication: current.communication,
            notificationsBusy: current.notificationsBusy,
            presenceBusy: current.presenceBusy,
            communicationBusy: current.communicationBusy,
            signingOut: current.signingOut,
          ),
          item: SettingsItem.promotional,
        ),
      );
    } on Failure catch (failure) {
      final current = state;
      if (current is! SettingsLoaded) return;
      emit(
        SettingsActionFailed(
          from: SettingsLoaded(
            isGirl: current.isGirl,
            presenceLocked: _locked,
            offlineAlertsEnabled: current.offlineAlertsEnabled,
            offlineAlertsBusy: current.offlineAlertsBusy,
            notificationsEnabled: current.notificationsEnabled,
            promotionalEnabled: start.promotionalEnabled,
            online: current.online,
            communication: current.communication,
            notificationsBusy: current.notificationsBusy,
            presenceBusy: current.presenceBusy,
            communicationBusy: current.communicationBusy,
            signingOut: current.signingOut,
          ),
          action: SettingsItem.promotional,
          failure: failure,
        ),
      );
    }
  }

  Future<void> _onOfflineAlerts(
    SettingsOfflineAlertsToggled event,
    Emitter<SettingsState> emit,
  ) async {
    final start = state;
    if (start is! SettingsLoaded ||
        !start.isGirl ||
        start.offlineAlertsEnabled == null ||
        start.offlineAlertsBusy ||
        start.signingOut) {
      return;
    }
    emit(
      SettingsLoaded(
        isGirl: start.isGirl,
        presenceLocked: _locked,
        notificationsEnabled: start.notificationsEnabled,
        promotionalEnabled: start.promotionalEnabled,
        promotionalBusy: start.promotionalBusy,
        online: start.online,
        offlineAlertsEnabled: event.enabled,
        offlineAlertsBusy: true,
        communication: start.communication,
        notificationsBusy: start.notificationsBusy,
        presenceBusy: start.presenceBusy,
        communicationBusy: start.communicationBusy,
      ),
    );
    try {
      final saved = await _setOfflineAlertsEnabled(event.enabled);
      final current = state;
      if (current is! SettingsLoaded) return;
      emit(
        SettingsSaved(
          from: SettingsLoaded(
            isGirl: current.isGirl,
            presenceLocked: _locked,
            notificationsEnabled: current.notificationsEnabled,
            promotionalEnabled: current.promotionalEnabled,
            promotionalBusy: current.promotionalBusy,
            online: current.online,
            offlineAlertsEnabled: saved,
            communication: current.communication,
            notificationsBusy: current.notificationsBusy,
            presenceBusy: current.presenceBusy,
            communicationBusy: current.communicationBusy,
            signingOut: current.signingOut,
          ),
          item: SettingsItem.offlineAlerts,
        ),
      );
    } on Failure catch (failure) {
      final current = state;
      if (current is! SettingsLoaded) return;
      emit(
        SettingsActionFailed(
          from: SettingsLoaded(
            isGirl: current.isGirl,
            presenceLocked: _locked,
            notificationsEnabled: current.notificationsEnabled,
            promotionalEnabled: current.promotionalEnabled,
            promotionalBusy: current.promotionalBusy,
            online: current.online,
            offlineAlertsEnabled: start.offlineAlertsEnabled,
            communication: current.communication,
            notificationsBusy: current.notificationsBusy,
            presenceBusy: current.presenceBusy,
            communicationBusy: current.communicationBusy,
            signingOut: current.signingOut,
          ),
          action: SettingsItem.offlineAlerts,
          failure: failure,
        ),
      );
    }
  }

  Future<void> _onPresence(
    SettingsPresenceToggled event,
    Emitter<SettingsState> emit,
  ) async {
    final start = state;
    if (start is! SettingsLoaded ||
        !start.isGirl ||
        start.presenceBusy ||
        start.signingOut) {
      return;
    }
    if (_locked) {
      emit(
        SettingsActionFailed(
          from: start,
          action: SettingsItem.presence,
          failure: const Failure(
            FailureKind.conflict,
            code: CallLockCodes.presenceLockedInCall,
          ),
        ),
      );
      return;
    }
    emit(
      SettingsLoaded(
        isGirl: start.isGirl,
        presenceLocked: _locked,
        offlineAlertsEnabled: start.offlineAlertsEnabled,
        offlineAlertsBusy: start.offlineAlertsBusy,
        notificationsEnabled: start.notificationsEnabled,
        promotionalEnabled: start.promotionalEnabled,
        promotionalBusy: start.promotionalBusy,
        online: event.online,
        communication: start.communication,
        notificationsBusy: start.notificationsBusy,
        presenceBusy: true,
        communicationBusy: start.communicationBusy,
      ),
    );
    try {
      final applied = await _setPresence(event.online);
      final current = state;
      if (current is! SettingsLoaded) return;
      emit(
        SettingsSaved(
          from: SettingsLoaded(
            isGirl: current.isGirl,
            presenceLocked: _locked,
            offlineAlertsEnabled: current.offlineAlertsEnabled,
            offlineAlertsBusy: current.offlineAlertsBusy,
            notificationsEnabled: current.notificationsEnabled,
            promotionalEnabled: current.promotionalEnabled,
            promotionalBusy: current.promotionalBusy,
            online: applied,
            communication: current.communication,
            notificationsBusy: current.notificationsBusy,
            communicationBusy: current.communicationBusy,
            signingOut: current.signingOut,
          ),
          item: SettingsItem.presence,
        ),
      );
    } on Failure catch (failure) {
      final current = state;
      if (current is! SettingsLoaded) return;
      emit(
        SettingsActionFailed(
          from: SettingsLoaded(
            isGirl: current.isGirl,
            presenceLocked: _locked,
            offlineAlertsEnabled: current.offlineAlertsEnabled,
            offlineAlertsBusy: current.offlineAlertsBusy,
            notificationsEnabled: current.notificationsEnabled,
            promotionalEnabled: current.promotionalEnabled,
            promotionalBusy: current.promotionalBusy,
            online: start.online,
            communication: current.communication,
            notificationsBusy: current.notificationsBusy,
            communicationBusy: current.communicationBusy,
            signingOut: current.signingOut,
          ),
          action: SettingsItem.presence,
          failure: failure,
        ),
      );
    }
  }

  Future<void> _onCommunication(
    SettingsCommunicationToggled event,
    Emitter<SettingsState> emit,
  ) async {
    final start = state;
    if (start is! SettingsLoaded ||
        !start.isGirl ||
        start.communicationBusy ||
        start.signingOut) {
      return;
    }
    final next = _toggled(start.communication, event.kind, event.enabled);
    // At least one way to reach her stays on; the server refuses none too.
    if (!next.anyOn || next == start.communication) return;
    emit(
      SettingsLoaded(
        isGirl: start.isGirl,
        presenceLocked: _locked,
        offlineAlertsEnabled: start.offlineAlertsEnabled,
        offlineAlertsBusy: start.offlineAlertsBusy,
        notificationsEnabled: start.notificationsEnabled,
        promotionalEnabled: start.promotionalEnabled,
        promotionalBusy: start.promotionalBusy,
        online: start.online,
        communication: next,
        notificationsBusy: start.notificationsBusy,
        presenceBusy: start.presenceBusy,
        communicationBusy: true,
      ),
    );
    final expected = _communicationBaseline ?? start.communication;
    try {
      final saved = await _setCommunicationSettings(next, expected: expected);
      _communicationBaseline = saved;
      final current = state;
      if (current is! SettingsLoaded) return;
      emit(
        SettingsSaved(
          from: SettingsLoaded(
            isGirl: current.isGirl,
            presenceLocked: _locked,
            offlineAlertsEnabled: current.offlineAlertsEnabled,
            offlineAlertsBusy: current.offlineAlertsBusy,
            notificationsEnabled: current.notificationsEnabled,
            promotionalEnabled: current.promotionalEnabled,
            promotionalBusy: current.promotionalBusy,
            online: current.online,
            communication: saved,
            notificationsBusy: current.notificationsBusy,
            presenceBusy: current.presenceBusy,
            signingOut: current.signingOut,
          ),
          item: SettingsItem.communication,
          kind: event.kind,
        ),
      );
    } on Failure catch (failure) {
      // A stale refusal wrote nothing: show what the server holds now.
      final stale = failure is StaleCommunicationSettings ? failure : null;
      if (stale != null) _communicationBaseline = stale.current;
      final current = state;
      if (current is! SettingsLoaded) return;
      emit(
        SettingsActionFailed(
          from: SettingsLoaded(
            isGirl: current.isGirl,
            presenceLocked: _locked,
            offlineAlertsEnabled: current.offlineAlertsEnabled,
            offlineAlertsBusy: current.offlineAlertsBusy,
            notificationsEnabled: current.notificationsEnabled,
            promotionalEnabled: current.promotionalEnabled,
            promotionalBusy: current.promotionalBusy,
            online: current.online,
            communication: stale?.current ?? start.communication,
            notificationsBusy: current.notificationsBusy,
            presenceBusy: current.presenceBusy,
            signingOut: current.signingOut,
          ),
          action: SettingsItem.communication,
          failure: failure,
        ),
      );
    }
  }

  CommunicationSettings _toggled(
    CommunicationSettings from,
    CommunicationKind kind,
    bool enabled,
  ) => CommunicationSettings(
    videoCall: kind == CommunicationKind.videoCall ? enabled : from.videoCall,
    audioCall: kind == CommunicationKind.audioCall ? enabled : from.audioCall,
    chat: kind == CommunicationKind.chat ? enabled : from.chat,
  );

  void _onPresenceApplied(
    SettingsPresenceApplied event,
    Emitter<SettingsState> emit,
  ) {
    final current = state;
    // Our own toggle reports its result itself.
    if (current is! SettingsLoaded ||
        !current.isGirl ||
        current.presenceBusy ||
        current.online == event.online) {
      return;
    }
    emit(
      SettingsLoaded(
        isGirl: current.isGirl,
        presenceLocked: _locked,
        offlineAlertsEnabled: current.offlineAlertsEnabled,
        offlineAlertsBusy: current.offlineAlertsBusy,
        notificationsEnabled: current.notificationsEnabled,
        promotionalEnabled: current.promotionalEnabled,
        promotionalBusy: current.promotionalBusy,
        online: event.online,
        communication: current.communication,
        notificationsBusy: current.notificationsBusy,
        communicationBusy: current.communicationBusy,
        signingOut: current.signingOut,
      ),
    );
  }

  void _onCallInProgress(
    SettingsCallInProgressChanged event,
    Emitter<SettingsState> emit,
  ) {
    _locked = event.inProgress;
    final current = state;
    if (current is! SettingsLoaded) return;
    emit(
      SettingsLoaded(
        isGirl: current.isGirl,
        presenceLocked: _locked,
        offlineAlertsEnabled: current.offlineAlertsEnabled,
        offlineAlertsBusy: current.offlineAlertsBusy,
        notificationsEnabled: current.notificationsEnabled,
        promotionalEnabled: current.promotionalEnabled,
        promotionalBusy: current.promotionalBusy,
        online: current.online,
        communication: current.communication,
        notificationsBusy: current.notificationsBusy,
        presenceBusy: current.presenceBusy,
        communicationBusy: current.communicationBusy,
        signingOut: current.signingOut,
      ),
    );
  }

  Future<void> _onSignOut(
    SettingsSignOutRequested event,
    Emitter<SettingsState> emit,
  ) async {
    final start = state;
    if (start is! SettingsLoaded || start.signingOut) return;
    if (_callInProgress()) {
      // A repeated refusal must be a new state or the page shows no second
      // toast: the plain screen is emitted first.
      final plain = SettingsLoaded(
        isGirl: start.isGirl,
        presenceLocked: _locked,
        offlineAlertsEnabled: start.offlineAlertsEnabled,
        offlineAlertsBusy: start.offlineAlertsBusy,
        notificationsEnabled: start.notificationsEnabled,
        promotionalEnabled: start.promotionalEnabled,
        promotionalBusy: start.promotionalBusy,
        online: start.online,
        communication: start.communication,
        notificationsBusy: start.notificationsBusy,
        presenceBusy: start.presenceBusy,
        communicationBusy: start.communicationBusy,
      );
      emit(plain);
      emit(
        SettingsActionFailed(
          from: plain,
          action: SettingsItem.signOut,
          failure: const Failure(
            FailureKind.conflict,
            code: CallLockCodes.signOutInCall,
          ),
        ),
      );
      return;
    }
    emit(
      SettingsLoaded(
        isGirl: start.isGirl,
        presenceLocked: _locked,
        offlineAlertsEnabled: start.offlineAlertsEnabled,
        offlineAlertsBusy: start.offlineAlertsBusy,
        notificationsEnabled: start.notificationsEnabled,
        promotionalEnabled: start.promotionalEnabled,
        promotionalBusy: start.promotionalBusy,
        online: start.online,
        communication: start.communication,
        notificationsBusy: start.notificationsBusy,
        presenceBusy: start.presenceBusy,
        communicationBusy: start.communicationBusy,
        signingOut: true,
      ),
    );
    try {
      await _signOut();
    } on Failure catch (failure) {
      if (isClosed) return;
      emit(
        SettingsActionFailed(
          from: SettingsLoaded(
            isGirl: start.isGirl,
            presenceLocked: _locked,
            offlineAlertsEnabled: start.offlineAlertsEnabled,
            offlineAlertsBusy: start.offlineAlertsBusy,
            notificationsEnabled: start.notificationsEnabled,
            promotionalEnabled: start.promotionalEnabled,
            promotionalBusy: start.promotionalBusy,
            online: start.online,
            communication: start.communication,
            notificationsBusy: start.notificationsBusy,
            presenceBusy: start.presenceBusy,
            communicationBusy: start.communicationBusy,
          ),
          action: SettingsItem.signOut,
          failure: failure,
        ),
      );
    }
  }

  @override
  Future<void> close() async {
    await _cancelSubscriptions();
    return super.close();
  }
}
