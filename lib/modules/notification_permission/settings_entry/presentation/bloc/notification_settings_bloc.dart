import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/entities/notification_permission_status.dart';
import '../../../domain/usecases/get_notification_permission_status.dart';
import '../../../domain/usecases/open_notification_settings.dart';
import '../../../domain/usecases/request_notification_permission.dart';

sealed class NotificationSettingsEvent extends Equatable {
  const NotificationSettingsEvent();

  @override
  List<Object?> get props => [];
}

final class NotificationSettingsStarted extends NotificationSettingsEvent {
  const NotificationSettingsStarted();
}

/// The app came back to the foreground (maybe from the phone settings).
final class NotificationSettingsResumed extends NotificationSettingsEvent {
  const NotificationSettingsResumed();
}

/// The tile button: turn on (system prompt, or the settings page when the
/// system will not ask) or manage.
final class NotificationSettingsActionPressed
    extends NotificationSettingsEvent {
  const NotificationSettingsActionPressed();
}

sealed class NotificationSettingsState extends Equatable {
  const NotificationSettingsState();

  @override
  List<Object?> get props => [];
}

final class NotificationSettingsLoading extends NotificationSettingsState {
  const NotificationSettingsLoading();
}

final class NotificationSettingsLoaded extends NotificationSettingsState {
  const NotificationSettingsLoaded(this.status);

  final NotificationPermissionStatus status;

  @override
  List<Object?> get props => [status];
}

/// The "enable later" entry in Settings: shows the phone notification
/// permission and turns it on (or opens the phone settings).
class NotificationSettingsBloc
    extends Bloc<NotificationSettingsEvent, NotificationSettingsState> {
  NotificationSettingsBloc({
    required GetNotificationPermissionStatus getStatus,
    required RequestNotificationPermission requestPermission,
    required OpenNotificationSettings openSettings,
  }) : _getStatus = getStatus,
       _requestPermission = requestPermission,
       _openSettings = openSettings,
       super(const NotificationSettingsLoading()) {
    on<NotificationSettingsStarted>(_refresh);
    on<NotificationSettingsResumed>(_refresh);
    on<NotificationSettingsActionPressed>(_onAction);
  }

  final GetNotificationPermissionStatus _getStatus;
  final RequestNotificationPermission _requestPermission;
  final OpenNotificationSettings _openSettings;

  Future<void> _refresh(
    NotificationSettingsEvent event,
    Emitter<NotificationSettingsState> emit,
  ) async {
    final status = await _getStatus();
    if (isClosed) return;
    emit(NotificationSettingsLoaded(status));
  }

  Future<void> _onAction(
    NotificationSettingsActionPressed event,
    Emitter<NotificationSettingsState> emit,
  ) async {
    final current = state;
    if (current is! NotificationSettingsLoaded) return;
    switch (current.status) {
      case NotificationPermissionStatus.granted ||
          NotificationPermissionStatus.permanentlyDenied:
        await _openSettings();
      case NotificationPermissionStatus.denied ||
          NotificationPermissionStatus.notDetermined:
        final status = await _requestPermission();
        if (isClosed) return;
        // A refusal right after a request is the member's answer: show the
        // new status, never open the phone settings by itself.
        emit(NotificationSettingsLoaded(status));
    }
  }
}
