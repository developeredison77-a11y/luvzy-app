import 'package:equatable/equatable.dart';

/// The reasons `POST /home/stories/{id}/reports` accepts.
enum StoryReportCategory {
  inappropriateMedia('inappropriate_media'),
  nudity('nudity'),
  harassment('harassment'),
  spam('spam'),
  fakeOrMisleading('fake_or_misleading'),
  other('other');

  const StoryReportCategory(this.wireName);

  final String wireName;
}

/// What the server did with a story report.
class StoryReportResult extends Equatable {
  const StoryReportResult({required this.duplicate});

  /// The member had already reported this story.
  final bool duplicate;

  @override
  List<Object?> get props => [duplicate];
}
