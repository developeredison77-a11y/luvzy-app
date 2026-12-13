import '../repositories/notifications_repository.dart';

/// Turns promotional notifications (offers and campaigns) on or off
/// (`PATCH /notification-preferences`); returns the saved value. Essential
/// notifications are not affected.
class SetPromotionalNotificationsEnabled {
  const SetPromotionalNotificationsEnabled(this._repository);

  final NotificationsRepository _repository;

  Future<bool> call(bool enabled) => _repository.setPromotionalEnabled(enabled);
}
