import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/entities/call_alerts.dart';
import '../../../domain/usecases/claim_call_alerts_auto_prompt.dart';
import '../../../domain/usecases/get_call_alerts_readiness.dart';
import '../../../domain/usecases/get_call_member_role.dart';
import '../../../domain/usecases/has_explained_call_alerts.dart';
import '../../../domain/usecases/mark_call_alerts_explained.dart';
import '../../../domain/usecases/open_call_alerts_settings.dart';
import '../../../domain/usecases/request_call_alerts_permission.dart';
import 'call_alerts_event.dart';
import 'call_alerts_state.dart';

/// Incoming-call alerts setup for girls: shows what is missing (notifications,
/// then the lock screen takeover) and walks through turning it on. Boys never
/// get a banner.
class CallAlertsBloc extends Bloc<CallAlertsEvent, CallAlertsState> {
  CallAlertsBloc({
    required GetCallMemberRole getMemberRole,
    required GetCallAlertsReadiness getReadiness,
    required RequestCallAlertsPermission requestPermission,
    required OpenCallAlertsSettings openSettings,
    required ClaimCallAlertsAutoPrompt claimAutoPrompt,
    required HasExplainedCallAlerts hasExplained,
    required MarkCallAlertsExplained markExplained,
    this.autoPrompt = true,
  }) : _getMemberRole = getMemberRole,
       _getReadiness = getReadiness,
       _requestPermission = requestPermission,
       _openSettings = openSettings,
       _claimAutoPrompt = claimAutoPrompt,
       _hasExplained = hasExplained,
       _markExplained = markExplained,
       super(const CallAlertsInitial()) {
    on<CallAlertsStarted>(_onStarted);
    on<CallAlertsResumed>(_onResumed);
    on<CallAlertsEnableRequested>(_onEnableRequested);
    on<CallAlertsExplanationAccepted>(_onExplanationAccepted);
    on<CallAlertsExplanationDismissed>(_onExplanationDismissed);
  }

  final GetCallMemberRole _getMemberRole;
  final GetCallAlertsReadiness _getReadiness;
  final RequestCallAlertsPermission _requestPermission;
  final OpenCallAlertsSettings _openSettings;
  final ClaimCallAlertsAutoPrompt _claimAutoPrompt;
  final HasExplainedCallAlerts _hasExplained;
  final MarkCallAlertsExplained _markExplained;

  /// Whether this bloc may open its own explanation by itself the first time
  /// notifications are found off. The app turns it off: the general
  /// notification prompt (notification_permission module) owns the first ask,
  /// so a girl is never asked twice. The banner button still works.
  final bool autoPrompt;

  bool get _isGirl => _getMemberRole() == 'girl';

  CallAlertsState _stateFor(CallAlertsReadiness readiness) {
    if (!readiness.notifications) return const CallAlertsNotificationsOff();
    if (!readiness.fullScreen) return const CallAlertsFullScreenOff();
    return const CallAlertsReady();
  }

  Future<void> _onStarted(
    CallAlertsStarted event,
    Emitter<CallAlertsState> emit,
  ) async {
    if (!_isGirl) return;
    final next = _stateFor(await _getReadiness());
    if (isClosed) return;
    if (next is CallAlertsNotificationsOff &&
        autoPrompt &&
        await _claimAutoPrompt()) {
      if (isClosed) return;
      emit(const CallAlertsExplaining());
      return;
    }
    emit(next);
  }

  Future<void> _onResumed(
    CallAlertsResumed event,
    Emitter<CallAlertsState> emit,
  ) async {
    if (!_isGirl || state is CallAlertsInitial) return;
    final next = _stateFor(await _getReadiness());
    if (isClosed) return;
    // Leave an open explanation alone while the member is still reading it.
    if (state is CallAlertsExplaining && next is CallAlertsNotificationsOff) {
      return;
    }
    emit(next);
  }

  Future<void> _onEnableRequested(
    CallAlertsEnableRequested event,
    Emitter<CallAlertsState> emit,
  ) async {
    if (!_isGirl) return;
    switch (state) {
      case CallAlertsNotificationsOff():
        if (await _hasExplained()) {
          await _enableNotifications(emit);
        } else if (!isClosed) {
          emit(const CallAlertsExplaining());
        }
      case CallAlertsFullScreenOff():
        await _openSettings(CallAlertsSetting.fullScreen);
      case CallAlertsInitial() || CallAlertsReady() || CallAlertsExplaining():
        break;
    }
  }

  Future<void> _onExplanationAccepted(
    CallAlertsExplanationAccepted event,
    Emitter<CallAlertsState> emit,
  ) async {
    if (state is! CallAlertsExplaining) return;
    await _markExplained();
    await _enableNotifications(emit);
  }

  void _onExplanationDismissed(
    CallAlertsExplanationDismissed event,
    Emitter<CallAlertsState> emit,
  ) {
    if (state is CallAlertsExplaining) {
      emit(const CallAlertsNotificationsOff());
    }
  }

  /// The system prompt; when the system will not show it (asked twice already,
  /// or the switch is off in the settings) go to the notification settings.
  Future<void> _enableNotifications(Emitter<CallAlertsState> emit) async {
    final result = await _requestPermission();
    if (isClosed) return;
    var readiness = await _getReadiness();
    if (isClosed) return;
    if (!readiness.notifications &&
        result != CallAlertsPermissionResult.denied) {
      await _openSettings(CallAlertsSetting.notifications);
      return emit(const CallAlertsNotificationsOff());
    }
    emit(_stateFor(readiness));
  }
}
