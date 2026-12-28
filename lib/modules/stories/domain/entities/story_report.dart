import 'package:equatable/equatable.dart';

/// The reasons `POST /home/stories/{id}/reports` accepts.
enum StoryReportCategory {
  inappropriateMedia('inappropriate_media'),
  nudity('nudity'),
  harassment('harassment'),
  spam('spam'),
  fakeOrMisleading('fake_or_misleading'),
  minorInvolved('minor_involved'),
  childExploitation('child_exploitation'),
  csam('csam'),
  seriousSafety('serious_safety'),
  other('other');

  const StoryReportCategory(this.wireName);

  final String wireName;
}

/// What the server did with a story report.
class StoryReportResult extends Equatable {
  const StoryReportResult({required this.duplicate, this.message});

  /// The member had already reported this story.
  final bool duplicate;

  /// The server's own wording for what happened, when it sent one.
  final String? message;

  @override
  List<Object?> get props => [duplicate, message];
}
