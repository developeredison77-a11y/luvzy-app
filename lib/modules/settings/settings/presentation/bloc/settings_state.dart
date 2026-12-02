import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';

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
/// matters for girls only.
class SettingsLoaded extends SettingsState {
  const SettingsLoaded({
    required this.isGirl,
    required this.notificationsEnabled,
    required this.online,
    this.notificationsBusy = false,
    this.presenceBusy = false,
    this.signingOut = false,
  });

  final bool isGirl;
  final bool notificationsEnabled;
  final bool online;
  final bool notificationsBusy;
  final bool presenceBusy;
  final bool signingOut;

  @override
  List<Object?> get props => [
    isGirl,
    notificationsEnabled,
    online,
    notificationsBusy,
    presenceBusy,
    signingOut,
  ];
}

/// Which setting a [SettingsSaved] or [SettingsActionFailed] is about.
enum SettingsItem { notifications, presence, signOut }

/// The server saved [item]; the values are the ones it returned.
final class SettingsSaved extends SettingsLoaded {
  SettingsSaved({required SettingsLoaded from, required this.item})
    : super(
        isGirl: from.isGirl,
        notificationsEnabled: from.notificationsEnabled,
        online: from.online,
        notificationsBusy: from.notificationsBusy,
        presenceBusy: from.presenceBusy,
        signingOut: from.signingOut,
      );

  final SettingsItem item;

  @override
  List<Object?> get props => [...super.props, item];
}

/// The server refused [action]; the values are back where they were.
final class SettingsActionFailed extends SettingsLoaded {
  SettingsActionFailed({
    required SettingsLoaded from,
    required this.action,
    required this.failure,
  }) : super(
         isGirl: from.isGirl,
         notificationsEnabled: from.notificationsEnabled,
         online: from.online,
         notificationsBusy: from.notificationsBusy,
         presenceBusy: from.presenceBusy,
         signingOut: from.signingOut,
       );

  final SettingsItem action;
  final Failure failure;

  @override
  List<Object?> get props => [...super.props, action, failure];
}
