import 'package:equatable/equatable.dart';

/// What the server allows for stories (`GET /home/stories/settings`).
class StorySettings extends Equatable {
  const StorySettings({
    this.enabled = true,
    this.commentsEnabled = true,
    this.reactionsEnabled = true,
    this.eligible = true,
    this.maxImageBytes,
    this.maxVideoBytes,
    this.maxVideoSeconds,
  });

  /// Stories are switched on.
  final bool enabled;
  final bool commentsEnabled;
  final bool reactionsEnabled;

  /// False for a member who may not use stories (a saved date of birth
  /// under 18).
  final bool eligible;

  /// Effective upload limits (null when the server did not state one).
  final int? maxImageBytes;
  final int? maxVideoBytes;
  final int? maxVideoSeconds;

  bool get usable => enabled && eligible;

  @override
  List<Object?> get props => [
    enabled,
    commentsEnabled,
    reactionsEnabled,
    eligible,
    maxImageBytes,
    maxVideoBytes,
    maxVideoSeconds,
  ];
}
