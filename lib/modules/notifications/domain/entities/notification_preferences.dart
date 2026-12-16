import 'package:equatable/equatable.dart';

/// The member's notification switches. [notificationsEnabled] covers
/// essential account, payment, chat and call notifications;
/// [promotionalEnabled] covers offers and campaigns only;
/// [offlineAlertsEnabled] (hosts only, null when the server does not send it)
/// covers the push telling her she was switched offline.
class NotificationPreferences extends Equatable {
  const NotificationPreferences({
    required this.notificationsEnabled,
    required this.promotionalEnabled,
    this.offlineAlertsEnabled,
  });

  final bool notificationsEnabled;
  final bool promotionalEnabled;
  final bool? offlineAlertsEnabled;

  @override
  List<Object?> get props => [
    notificationsEnabled,
    promotionalEnabled,
    offlineAlertsEnabled,
  ];
}
