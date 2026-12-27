import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../auth/domain/entities/communication_settings.dart';

sealed class SettingsState extends Equatable {
  const SettingsState();

  @override
  List<Object?> get props => [];
}

final class SettingsInitial extends SettingsState {
  const SettingsInitial();
}

final class SettingsLoading extends SettingsState {
  const SettingsLoading();
}

final class SettingsFailure extends SettingsState {
  const SettingsFailure(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

/// The settings are on screen. [notificationsEnabled] and [online] are the
/// values shown (changed at once, reverted if the server refuses); [online]
/// matters for girls only. [communication] is how boys may reach her (girls
/// only; all on for boys, unused).
class SettingsLoaded extends SettingsState {
  const SettingsLoaded({
    required this.isGirl,
    required this.notificationsEnabled,
    required this.online,
    this.offlineAlertsEnabled,
    this.offlineAlertsBusy = false,
    this.promotionalEnabled = true,
    this.promotionalBusy = false,
    this.notificationsBusy = false,
    this.communication = const CommunicationSettings(),
    this.presenceBusy = false,
    this.communicationBusy = false,
    this.signingOut = false,
    this.presenceLocked = false,
  });

  final bool isGirl;
  final bool notificationsEnabled;
  final bool online;

  /// A host's "Offline alerts" push switch; null when the server does not
  /// offer it (boys, or it could not be read), so the row stays hidden.
  final bool? offlineAlertsEnabled;

  /// The offline-alerts switch is being saved.
  final bool offlineAlertsBusy;

  /// Promotional notifications (offers and campaigns); essential ones follow
  /// [notificationsEnabled] only.
  final bool promotionalEnabled;

  /// The promotional switch is being saved.
  final bool promotionalBusy;
  final CommunicationSettings communication;
  final bool notificationsBusy;
  final bool presenceBusy;

  /// A communication change is being saved.
  final bool communicationBusy;
  final bool signingOut;

  /// A host in a call cannot change her status; the switch is disabled.
  final bool presenceLocked;

  @override
  List<Object?> get props => [
    isGirl,
    notificationsEnabled,
    online,
    offlineAlertsEnabled,
    offlineAlertsBusy,
    promotionalEnabled,
    promotionalBusy,
    communication,
    notificationsBusy,
    presenceBusy,
    communicationBusy,
    signingOut,
    presenceLocked,
  ];
}

/// Which setting a [SettingsSaved] or [SettingsActionFailed] is about.
enum SettingsItem {
  notifications,
  promotional,
  offlineAlerts,
  presence,
  communication,
  signOut,
}

/// The server saved [item]; the values are the ones it returned.
final class SettingsSaved extends SettingsLoaded {
  SettingsSaved({required SettingsLoaded from, required this.item, this.kind})
    : super(
        isGirl: from.isGirl,
        offlineAlertsEnabled: from.offlineAlertsEnabled,
        offlineAlertsBusy: from.offlineAlertsBusy,
        notificationsEnabled: from.notificationsEnabled,
        promotionalEnabled: from.promotionalEnabled,
        promotionalBusy: from.promotionalBusy,
        online: from.online,
        communication: from.communication,
        notificationsBusy: from.notificationsBusy,
        presenceBusy: from.presenceBusy,
        communicationBusy: from.communicationBusy,
        signingOut: from.signingOut,
        presenceLocked: from.presenceLocked,
      );

  final SettingsItem item;

  /// Which way of being reached changed, for [SettingsItem.communication].
  final CommunicationKind? kind;

  @override
  List<Object?> get props => [...super.props, item, kind];
}

/// The server refused [action]; the values are back where they were.
final class SettingsActionFailed extends SettingsLoaded {
  SettingsActionFailed({
    required SettingsLoaded from,
    required this.action,
    required this.failure,
  }) : super(
         isGirl: from.isGirl,
         offlineAlertsEnabled: from.offlineAlertsEnabled,
         offlineAlertsBusy: from.offlineAlertsBusy,
         notificationsEnabled: from.notificationsEnabled,
         promotionalEnabled: from.promotionalEnabled,
         promotionalBusy: from.promotionalBusy,
         online: from.online,
         communication: from.communication,
         notificationsBusy: from.notificationsBusy,
         presenceBusy: from.presenceBusy,
         communicationBusy: from.communicationBusy,
         signingOut: from.signingOut,
         presenceLocked: from.presenceLocked,
       );

  final SettingsItem action;
  final Failure failure;

  @override
  List<Object?> get props => [...super.props, action, failure];
}
