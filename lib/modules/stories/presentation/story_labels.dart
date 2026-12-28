import '../../../core/text/text.dart';
import '../domain/entities/story.dart';
import '../domain/entities/story_report.dart';

/// "Just now", "5m ago", "3h ago", "2d ago".
String storyAgo(AppText l10n, DateTime? at, {DateTime? now}) {
  if (at == null) return l10n.storiesViewerToday;
  final diff = (now ?? DateTime.now()).difference(at);
  if (diff.inMinutes < 1) return l10n.storiesViewerJustNow;
  if (diff.inMinutes < 60) return l10n.storiesViewerMinutesAgo(diff.inMinutes);
  if (diff.inHours < 24) return l10n.storiesViewerHoursAgo(diff.inHours);
  return l10n.storiesViewerDaysAgo(diff.inDays);
}

/// Short age of a comment: "now", "5m", "3h", "2d".
String commentAgo(AppText l10n, DateTime? at, {DateTime? now}) {
  if (at == null) return '';
  final diff = (now ?? DateTime.now()).difference(at);
  if (diff.inMinutes < 1) return l10n.storiesCommentsAgoNow;
  if (diff.inMinutes < 60) {
    return l10n.storiesCommentsAgoMinutes(diff.inMinutes);
  }
  if (diff.inHours < 24) return l10n.storiesCommentsAgoHours(diff.inHours);
  return l10n.storiesCommentsAgoDays(diff.inDays);
}

/// Where one of the member's own stories is in its life.
String storyStatusLabel(AppText l10n, Story story, {DateTime? now}) =>
    switch (story.status) {
      StoryStatus.pending => l10n.storiesViewerStatusPending,
      StoryStatus.rejected =>
        story.rejectionReason == null
            ? l10n.storiesViewerStatusRejected
            : l10n.storiesViewerStatusRejectedReason(story.rejectionReason!),
      StoryStatus.expired => l10n.storiesViewerStatusExpired,
      StoryStatus.removed => l10n.storiesStatusRemoved,
      StoryStatus.hidden => l10n.storiesStatusHidden,
      StoryStatus.approved =>
        story.publishedAt == null
            ? l10n.storiesViewerStatusLive
            : l10n.storiesViewerStatusLiveAgo(
                storyAgo(l10n, story.publishedAt, now: now),
              ),
    };

String storyReportLabel(
  AppText l10n,
  StoryReportCategory category,
) => switch (category) {
  StoryReportCategory.inappropriateMedia =>
    l10n.storiesReportInappropriateMedia,
  StoryReportCategory.nudity => l10n.storiesReportNudity,
  StoryReportCategory.harassment => l10n.storiesReportHarassment,
  StoryReportCategory.spam => l10n.storiesReportSpam,
  StoryReportCategory.fakeOrMisleading => l10n.storiesReportFakeOrMisleading,
  StoryReportCategory.minorInvolved => l10n.safetyReportCategoryMinorInvolved,
  StoryReportCategory.childExploitation =>
    l10n.safetyReportCategoryChildExploitation,
  StoryReportCategory.csam => l10n.safetyReportCategoryCsam,
  StoryReportCategory.seriousSafety => l10n.safetyReportCategorySeriousSafety,
  StoryReportCategory.other => l10n.storiesReportOther,
};
