import '../repositories/notifications_repository.dart';

/// Turns the member's notifications on or off
/// (`PATCH /notification-preferences`); returns the saved value.
class SetNotificationsEnabled {
  const SetNotificationsEnabled(this._repository);

  final NotificationsRepository _repository;

  Future<bool> call(bool enabled) => _repository.setEnabled(enabled);
}
