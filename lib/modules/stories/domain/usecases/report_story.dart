import '../entities/story_report.dart';
import '../repositories/stories_repository.dart';

class ReportStory {
  const ReportStory(this._repository);

  final StoriesRepository _repository;

  Future<StoryReportResult> call(
    int storyId,
    StoryReportCategory category, {
    String description = '',
  }) => _repository.report(storyId, category, description: description);
}
