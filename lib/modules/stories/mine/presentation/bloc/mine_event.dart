import 'dart:async';

import 'package:equatable/equatable.dart';

import '../../../domain/entities/story.dart';

sealed class MineEvent extends Equatable {
  const MineEvent();

  @override
  List<Object?> get props => [];
}

final class MineStarted extends MineEvent {
  const MineStarted();
}

final class MineRetried extends MineEvent {
  const MineRetried();
}

/// Reload (pull to refresh, a realtime change). [done] completes when the
/// reload ended.
final class MineRefreshRequested extends MineEvent {
  const MineRefreshRequested({this.done});

  final Completer<void>? done;

  @override
  List<Object?> get props => [done];
}

final class MineDeleteRequested extends MineEvent {
  const MineDeleteRequested(this.story);

  final Story story;

  @override
  List<Object?> get props => [story];
}
