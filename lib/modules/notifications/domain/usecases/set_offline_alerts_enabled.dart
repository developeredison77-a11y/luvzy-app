import '../repositories/notifications_repository.dart';

/// Turns a host's offline alerts (the push telling her she was switched
/// offline) on or off (`PATCH /notification-preferences`); returns the saved
/// value. Hosts only.
class SetOfflineAlertsEnabled {
  const SetOfflineAlertsEnabled(this._repository);

  final NotificationsRepository _repository;

  Future<bool> call(bool enabled) =>
      _repository.setOfflineAlertsEnabled(enabled);
}
