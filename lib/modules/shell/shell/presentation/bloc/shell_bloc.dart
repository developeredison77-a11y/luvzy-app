import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../calls/domain/entities/call_activity.dart';
import '../../../../calls/domain/usecases/watch_call_activity.dart';
import '../../../../chat/domain/entities/chat_activity.dart';
import '../../../../chat/domain/usecases/get_chat_unread_count.dart';
import '../../../../chat/domain/usecases/watch_chat_activity.dart';
import '../../../../chat/domain/usecases/watch_chat_changes.dart';
import '../../../../notifications/domain/usecases/get_unread_notification_count.dart';
import '../../../../notifications/domain/usecases/watch_notification_changes.dart';
import '../../../../profile/domain/entities/my_profile.dart';
import '../../../../profile/domain/usecases/get_my_profile.dart';
import '../../../../../core/errors/call_lock_codes.dart';
import '../../../../profile/domain/usecases/set_presence.dart';
import '../../../../profile/domain/usecases/watch_auto_offline.dart';
import '../../../../profile/domain/usecases/watch_presence.dart';
import '../../../../profile/domain/usecases/watch_profile_changes.dart';
import '../../../../wallet/domain/usecases/get_wallet_summary.dart';
import '../../../../wallet/domain/usecases/watch_wallet_changes.dart';
import 'shell_event.dart';
import 'shell_state.dart';

/// The signed-in shell: who the member is (role, name, photo), the girl's
/// presence, the boy's coin balance and the notification and chat badges.
/// Everything follows realtime changes; there are no polling timers here.
/// A part that fails to load keeps its last value.
class ShellBloc extends Bloc<ShellEvent, ShellState> {
  ShellBloc({
    required GetMyProfile getMyProfile,
    required WatchProfileChanges watchProfileChanges,
    required SetPresence setPresence,
    required WatchPresence watchPresence,
    required WatchAutoOffline watchAutoOffline,
    required GetUnreadNotificationCount getUnreadNotifications,
    required WatchNotificationChanges watchNotificationChanges,
    required GetChatUnreadCount getChatUnread,
    required WatchChatChanges watchChatChanges,
    required WatchChatActivity watchChatActivity,
    required GetWalletSummary getWalletSummary,
    required WatchWalletChanges watchWalletChanges,
    required WatchCallActivity watchCallActivity,
    bool Function()? callInProgress,
    Stream<bool>? callInProgressChanges,
  }) : _getMyProfile = getMyProfile,
       _watchProfileChanges = watchProfileChanges,
       _setPresence = setPresence,
       _watchPresence = watchPresence,
       _watchAutoOffline = watchAutoOffline,
       _getUnreadNotifications = getUnreadNotifications,
       _watchNotificationChanges = watchNotificationChanges,
       _getChatUnread = getChatUnread,
       _watchChatChanges = watchChatChanges,
       _watchChatActivity = watchChatActivity,
       _getWalletSummary = getWalletSummary,
       _watchWalletChanges = watchWalletChanges,
       _watchCallActivity = watchCallActivity,
       _callInProgress = callInProgress ?? _never,
       _callInProgressChanges = callInProgressChanges,
       super(const ShellInitial()) {
    on<ShellStarted>(_onStarted);
    on<ShellProfileRefreshRequested>(_onProfile);
    on<ShellNotificationsRefreshRequested>((event, emit) async {
      await _recoverProfile(emit);
      await _loadNotifications(emit);
    });
    on<ShellChatsRefreshRequested>((event, emit) async {
      await _recoverProfile(emit);
      await _loadChats(emit);
    });
    on<ShellWalletRefreshRequested>((event, emit) => _loadWallet(emit));
    on<ShellBalanceReported>(_onBalanceReported);
    on<ShellChatsRead>(_onChatsRead);
    on<ShellPresenceToggled>(_onPresenceToggled);
    on<ShellPresenceApplied>(_onPresenceApplied);
    on<ShellAutoOfflineReported>(_onAutoOffline);
    on<ShellCallInProgressChanged>(_onCallInProgress);
  }

  final GetMyProfile _getMyProfile;
  final WatchProfileChanges _watchProfileChanges;
  final SetPresence _setPresence;
  final WatchPresence _watchPresence;
  final WatchAutoOffline _watchAutoOffline;
  final GetUnreadNotificationCount _getUnreadNotifications;
  final WatchNotificationChanges _watchNotificationChanges;
  final GetChatUnreadCount _getChatUnread;
  final WatchChatChanges _watchChatChanges;
  final WatchChatActivity _watchChatActivity;
  final GetWalletSummary _getWalletSummary;
  final WatchWalletChanges _watchWalletChanges;
  final WatchCallActivity _watchCallActivity;
  final bool Function() _callInProgress;
  final Stream<bool>? _callInProgressChanges;

  final List<StreamSubscription<Object?>> _subscriptions = [];
  bool _started = false;

  // The model behind the header; every emit builds a new state from it.
  MyProfile? _profile;
  bool _online = true;
  bool _presenceBusy = false;
  bool _locked = false;

  static bool _never() => false;
  int? _balance;
  int _notifications = 0;
  int _chats = 0;
  int _profileGeneration = 0;
  int _walletGeneration = 0;
  int _notificationsGeneration = 0;
  int _chatsGeneration = 0;

  /// The role the auth gate resolved, until the profile itself loads.
  String? _roleHint;

  String? get _role => _profile?.role ?? _roleHint;

  bool get _isBoy => _role == 'boy';

  void _emitModel(
    Emitter<ShellState> emit, {
    Failure? presenceFailure,
    bool presenceChanged = false,
    bool autoOffline = false,
  }) {
    if (isClosed) return;
    final profile = _profile;
    if (profile == null) {
      emit(ShellInitial(unreadNotifications: _notifications));
    } else if (presenceFailure != null) {
      emit(
        ShellPresenceFailed(
          failure: presenceFailure,
          role: profile.role,
          name: profile.name,
          photoUrl: profile.photoUrl,
          online: _online,
          balance: _balance,
          unreadNotifications: _notifications,
          unreadChats: _chats,
          presenceLocked: _locked,
        ),
      );
    } else if (autoOffline) {
      emit(
        ShellAutoOffline(
          role: profile.role,
          name: profile.name,
          photoUrl: profile.photoUrl,
          online: _online,
          balance: _isBoy ? _balance : null,
          unreadNotifications: _notifications,
          unreadChats: _chats,
          presenceLocked: _locked,
        ),
      );
    } else if (presenceChanged) {
      emit(
        ShellPresenceChanged(
          role: profile.role,
          name: profile.name,
          photoUrl: profile.photoUrl,
          online: _online,
          balance: _isBoy ? _balance : null,
          unreadNotifications: _notifications,
          unreadChats: _chats,
          presenceLocked: _locked,
        ),
      );
    } else {
      emit(
        ShellReady(
          role: profile.role,
          name: profile.name,
          photoUrl: profile.photoUrl,
          online: _online,
          presenceBusy: _presenceBusy,
          balance: _isBoy ? _balance : null,
          unreadNotifications: _notifications,
          unreadChats: _chats,
          presenceLocked: _locked,
        ),
      );
    }
  }

  Future<void> _onStarted(ShellStarted event, Emitter<ShellState> emit) async {
    if (_started) return;
    _started = true;
    _subscriptions
      ..add(
        _watchProfileChanges().listen(
          (_) => add(const ShellProfileRefreshRequested()),
        ),
      )
      ..add(
        _watchPresence().listen((online) => add(ShellPresenceApplied(online))),
      )
      ..add(
        _watchAutoOffline().listen(
          (_) => add(const ShellAutoOfflineReported()),
        ),
      )
      ..add(
        _watchNotificationChanges(
          includeLocalReads: true,
        ).listen((_) => add(const ShellNotificationsRefreshRequested())),
      )
      ..add(
        _watchChatChanges().listen(
          (_) => add(const ShellChatsRefreshRequested()),
        ),
      )
      ..add(_watchChatActivity().listen(_onChatActivity))
      ..add(
        _watchWalletChanges().listen(
          (_) => add(const ShellWalletRefreshRequested()),
        ),
      )
      ..add(_watchCallActivity().listen(_onCallActivity));
    final changes = _callInProgressChanges;
    if (changes != null) {
      _subscriptions.add(
        changes.listen(
          (inProgress) => add(ShellCallInProgressChanged(inProgress)),
        ),
      );
    }
    _locked = _callInProgress();
    _roleHint = event.roleHint;
    // Nothing waits on the profile: the badges and the balance (the role
    // comes from the gate) load beside it.
    await Future.wait([
      _loadProfile(emit, refresh: false).then((_) async {
        // Without a role hint the balance waits for the profile's role.
        if (event.roleHint == null && _profile != null) await _loadWallet(emit);
      }),
      _loadNotifications(emit),
      _loadChats(emit),
      _loadWallet(emit),
    ]);
  }

  void _onChatActivity(ChatActivity activity) {
    if (isClosed) return;
    switch (activity) {
      case ChatMessagesRead(:final count):
        add(ShellChatsRead(count));
      case ChatCoinsSpent():
        add(const ShellWalletRefreshRequested());
    }
  }

  void _onCallActivity(CallActivity activity) {
    if (isClosed) return;
    switch (activity) {
      case CallBalanceReported(:final balance):
        add(ShellBalanceReported(balance));
      case CallFinished():
        add(const ShellWalletRefreshRequested());
      case IncomingRingEnded() || IncomingListeningResumed():
        // The server sets a host offline after unanswered calls.
        add(const ShellProfileRefreshRequested());
    }
  }

  Future<void> _onProfile(
    ShellProfileRefreshRequested event,
    Emitter<ShellState> emit,
  ) async {
    final hadProfile = _profile != null;
    await _loadProfile(emit, refresh: true);
    // A late first profile makes the role known: the balance can load now.
    if (!hadProfile && _profile != null && _balance == null) {
      await _loadWallet(emit);
    }
  }

  /// The `GET /home` details (only the girl's presence is read from them)
  /// load for girls only. [refresh] reads the account from the server,
  /// otherwise the cached one is used.
  Future<MyProfile> _fetchProfile({required bool refresh}) async {
    final girl = _role == MyProfile.roleGirl;
    final profile = await _getMyProfile(refresh: refresh, details: girl);
    if (girl || !profile.isGirl) return profile;
    // The role was unknown or wrong: the presence still has to load.
    return _getMyProfile(refresh: false, details: true);
  }

  Future<void> _loadProfile(
    Emitter<ShellState> emit, {
    required bool refresh,
  }) async {
    final generation = ++_profileGeneration;
    try {
      final profile = await _fetchProfile(refresh: refresh);
      if (generation != _profileGeneration || isClosed) return;
      _profile = profile;
      if (!_presenceBusy) _online = profile.online;
      _emitModel(emit);
    } on Failure {
      // The header keeps what it shows.
    }
  }

  /// A profile that failed at start is retried on the next refresh trigger,
  /// so the header's role-specific actions come back without a restart.
  Future<void> _recoverProfile(Emitter<ShellState> emit) async {
    if (_profile != null) return;
    await _loadProfile(emit, refresh: true);
    if (_profile != null) await _loadWallet(emit);
  }

  Future<void> _loadNotifications(Emitter<ShellState> emit) async {
    final generation = ++_notificationsGeneration;
    try {
      final count = await _getUnreadNotifications();
      if (generation != _notificationsGeneration || isClosed) return;
      _notifications = count;
      _emitModel(emit);
    } on Failure {
      // Keeps the last count.
    }
  }

  Future<void> _loadChats(Emitter<ShellState> emit) async {
    final generation = ++_chatsGeneration;
    try {
      final count = await _getChatUnread();
      if (generation != _chatsGeneration || isClosed) return;
      _chats = count;
      _emitModel(emit);
    } on Failure {
      // Keeps the last count.
    }
  }

  /// Only members who buy coins (boys) show, and so load, a balance.
  Future<void> _loadWallet(Emitter<ShellState> emit) async {
    if (!_isBoy) return;
    final generation = ++_walletGeneration;
    try {
      final summary = await _getWalletSummary();
      if (generation != _walletGeneration || isClosed) return;
      _balance = summary.balance;
      _emitModel(emit);
    } on Failure {
      // Keeps the last balance; an unknown one stays unknown.
    }
  }

  void _onBalanceReported(
    ShellBalanceReported event,
    Emitter<ShellState> emit,
  ) {
    if (!_isBoy) return;
    // The call's report is newer than any read still on its way.
    _walletGeneration++;
    _balance = event.balance;
    _emitModel(emit);
  }

  void _onChatsRead(ShellChatsRead event, Emitter<ShellState> emit) {
    // A count read before these messages were read is now stale.
    _chatsGeneration++;
    final left = _chats - event.count;
    _chats = left < 0 ? 0 : left;
    _emitModel(emit);
  }

  Future<void> _onPresenceToggled(
    ShellPresenceToggled event,
    Emitter<ShellState> emit,
  ) async {
    final profile = _profile;
    if (profile == null || !profile.isGirl || _presenceBusy) return;
    if (_locked) {
      _emitModel(
        emit,
        presenceFailure: const Failure(
          FailureKind.conflict,
          code: CallLockCodes.presenceLockedInCall,
        ),
      );
      return;
    }
    final before = _online;
    _online = event.online;
    _presenceBusy = true;
    _emitModel(emit);
    try {
      _online = await _setPresence(event.online);
      _presenceBusy = false;
      _emitModel(emit, presenceChanged: true);
    } on Failure catch (failure) {
      _online = before;
      _presenceBusy = false;
      _emitModel(emit, presenceFailure: failure);
    }
  }

  /// The server set the host offline after missed calls: the switch shows it
  /// at once and the page tells her why (the profile reload that follows
  /// confirms it).
  void _onAutoOffline(
    ShellAutoOfflineReported event,
    Emitter<ShellState> emit,
  ) {
    final profile = _profile;
    if (profile == null || !profile.isGirl) return;
    _online = false;
    _emitModel(emit, autoOffline: true);
  }

  void _onCallInProgress(
    ShellCallInProgressChanged event,
    Emitter<ShellState> emit,
  ) {
    _locked = event.inProgress;
    _emitModel(emit);
  }

  void _onPresenceApplied(
    ShellPresenceApplied event,
    Emitter<ShellState> emit,
  ) {
    if (_profile == null || _presenceBusy) return;
    _online = event.online;
    _emitModel(emit);
  }

  @override
  Future<void> close() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    return super.close();
  }
}
