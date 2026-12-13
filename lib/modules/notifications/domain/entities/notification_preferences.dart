import 'package:equatable/equatable.dart';

/// The member's two notification switches. [notificationsEnabled] covers
/// essential account, payment, chat and call notifications;
/// [promotionalEnabled] covers offers and campaigns only.
class NotificationPreferences extends Equatable {
  const NotificationPreferences({
    required this.notificationsEnabled,
    required this.promotionalEnabled,
  });

  final bool notificationsEnabled;
  final bool promotionalEnabled;

  @override
  List<Object?> get props => [notificationsEnabled, promotionalEnabled];
}
