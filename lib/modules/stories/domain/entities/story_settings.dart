import 'package:equatable/equatable.dart';

import '../../../../core/media/upload_limits.dart';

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
    this.remainingToday,
    this.uploadLimits = UploadLimits.fallback,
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

  /// Uploads left under today's daily cap (null when the server did not
  /// say).
  final int? remainingToday;

  /// Accepted photo and video formats (and sizes) as the server publishes
  /// them; today's formats when it does not.
  final UploadLimits uploadLimits;

  bool get usable => enabled && eligible;

  /// The member may add another story today: hide "Add story" once the
  /// daily cap is used up.
  bool get canAddToday => (remainingToday ?? 1) > 0;

  @override
  List<Object?> get props => [
    enabled,
    commentsEnabled,
    reactionsEnabled,
    eligible,
    maxImageBytes,
    maxVideoBytes,
    maxVideoSeconds,
    remainingToday,
    uploadLimits,
  ];
}
