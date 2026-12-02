import 'dart:async';

import 'package:equatable/equatable.dart';

import '../../../domain/entities/active_profile.dart';

sealed class ActiveMembersEvent extends Equatable {
  const ActiveMembersEvent();

  @override
  List<Object?> get props => [];
}

final class ActiveMembersStarted extends ActiveMembersEvent {
  const ActiveMembersStarted();
}

final class ActiveMembersRetried extends ActiveMembersEvent {
  const ActiveMembersRetried();
}

final class ActiveMembersRefreshRequested extends ActiveMembersEvent {
  const ActiveMembersRefreshRequested({this.done});

  final Completer<void>? done;
}

/// The interest button on an online member: send, or withdraw when sent.
final class ActiveMembersInterestToggled extends ActiveMembersEvent {
  const ActiveMembersInterestToggled(this.profile);

  final ActiveProfile profile;

  @override
  List<Object?> get props => [profile];
}
