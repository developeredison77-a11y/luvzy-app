import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';

import '../../../../../core/api/media_auth.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/busy_spinner.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import '../../../domain/entities/story.dart';
import '../../../domain/entities/story_report.dart';
import '../../../presentation/story_labels.dart';
import '../bloc/viewer_bloc.dart';
import '../bloc/viewer_event.dart';
import '../bloc/viewer_state.dart';
import '../widgets/story_media_view.dart';

class StoryViewerPage extends StatefulWidget {
  const StoryViewerPage({super.key});
  @override
  State<StoryViewerPage> createState() => _StoryViewerPageState();
}

class _StoryViewerPageState extends State<StoryViewerPage>
    with WidgetsBindingObserver {
  Timer? timer;
  VideoPlayerController? video;
  int? storyId;
  int load = 0;

  /// Fill of the current bar; only the bars rebuild on a tick.
  final ValueNotifier<double> progress = ValueNotifier<double>(0);

  /// The member is holding a finger on the story.
  bool pressing = false;
  bool modal = false;
  bool deleting = false;
  bool videoFailed = false;

  /// The app is in the foreground.
  bool resumed = true;

  /// Another route covers the viewer (its tickers are switched off).
  bool covered = false;

  /// Playback (progress and video) is held while the member presses and holds
  /// the story, a sheet or page is open over it, the app is in the
  /// background, or another route covers it.
  bool get holding => pressing || modal || !resumed || covered;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    covered = !TickerMode.of(context);
    syncPlayback();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    resumed = state == AppLifecycleState.resumed;
    syncPlayback();
    // Back from the background: stories may have been switched off.
    if (resumed && mounted) {
      context.read<ViewerBloc>().add(const ViewerRefreshRequested());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    load++;
    timer?.cancel();
    timer = null;
    progress.dispose();
    video?.dispose();
    video = null;
    super.dispose();
  }

  /// Pauses or plays the video together with the progress timer.
  void syncPlayback() {
    final controller = video;
    if (controller == null || !controller.value.isInitialized) return;
    if (holding) {
      if (controller.value.isPlaying) unawaited(controller.pause());
    } else if (!controller.value.isPlaying) {
      unawaited(controller.play());
    }
  }

  /// Changes a hold flag and brings the video in line with it.
  void hold(VoidCallback change) {
    setState(change);
    syncPlayback();
  }

  Future<void> showStory(Story story) async {
    final generation = ++load;
    storyId = story.id;
    progress.value = 0;
    videoFailed = false;
    final old = video;
    video = null;
    await old?.dispose();
    if (!mounted || generation != load) return;
    setState(() {});
    if (story.isVideo) {
      final auth = context.read<MediaAuth>();
      final url = auth.resolve(story.mediaUrl);
      final headers = await auth.headersFor(url);
      if (!mounted || generation != load) return;
      final next = VideoPlayerController.networkUrl(
        Uri.parse(url),
        httpHeaders: headers,
      );
      video = next;
      try {
        await next.initialize();
        if (!mounted || generation != load) return;
        if (mounted && generation == load) {
          setState(() {});
          syncPlayback();
        }
      } catch (_) {
        if (mounted && generation == load) setState(() => videoFailed = true);
      }
    }
  }

  void startTimer() {
    timer ??= Timer.periodic(const Duration(milliseconds: 65), (_) {
      if (!mounted || holding) return;
      final state = context.read<ViewerBloc>().state;
      if (state is! ViewerReady) return;
      if (state.story.isVideo &&
          video?.value.isInitialized != true &&
          !videoFailed) {
        return;
      }
      final seconds = state.story.isVideo && video?.value.isInitialized == true
          ? video!.value.duration.inMilliseconds.clamp(1000, 60000) / 1000
          : 6.5;
      progress.value += .065 / seconds;
      if (progress.value >= 1) {
        context.read<ViewerBloc>().add(const ViewerNextRequested());
      }
    });
  }

  Future<void> report() async {
    hold(() => modal = true);
    final category = await showModalBottomSheet<StoryReportCategory>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    appText.storiesReportTitle,
                    style: Styles.quicksand17Bold,
                  ),
                ),
              ),
              for (final option in StoryReportCategory.values)
                ListTile(
                  leading: const Icon(Icons.flag_outlined, color: Palette.gold),
                  title: Text(storyReportLabel(appText, option)),
                  onTap: () => Navigator.pop(context, option),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    hold(() => modal = false);
    if (category != null) {
      context.read<ViewerBloc>().add(ViewerReportRequested(category));
    }
  }

  /// The own story's "more" sheet (Facebook style): Delete story.
  Future<void> more() async {
    hold(() => modal = true);
    final chosen = await showModalBottomSheet<bool>(
      context: context,
      builder: (context) => SafeArea(
        child: ListTile(
          leading: const Icon(Icons.delete_outline, color: Palette.danger),
          title: Text(appText.storiesDeleteMenuItem),
          onTap: () => Navigator.pop(context, true),
        ),
      ),
    );
    if (!mounted) return;
    hold(() => modal = false);
    if (chosen == true) await delete();
  }

  Future<void> delete() async {
    hold(() => modal = true);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Palette.surface2,
        title: Text(appText.storiesDeleteTitle),
        content: Text(appText.storiesDeleteMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(appText.commonActionCancel),
          ),
          GradientButton(
            compact: true,
            label: appText.storiesDeleteConfirm,
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );
    if (!mounted) return;
    hold(() => modal = false);
    if (confirmed == true) {
      setState(() => deleting = true);
      context.read<ViewerBloc>().add(const ViewerDeleteRequested());
    }
  }

  @override
  Widget build(BuildContext context) => BlocConsumer<ViewerBloc, ViewerState>(
    listener: (context, state) {
      if (state is ViewerFinished) {
        context.pop();
      } else if (state is ViewerStoriesDisabled) {
        AppToast.info(context, appText.storiesTurnedOff);
        context.pop();
      } else if (state is ViewerReady) {
        if (storyId != state.story.id) {
          unawaited(showStory(state.story));
          startTimer();
        }
        if (state is ViewerActionFailed) {
          if (deleting) setState(() => deleting = false);
          AppToast.error(context, appText.failureMessage(state.actionFailure));
        }
        if (state is ViewerReported) {
          final message = state.result.message?.trim();
          AppToast.success(
            context,
            message != null && message.isNotEmpty
                ? message
                : state.duplicate
                ? appText.storiesReportDuplicate
                : appText.storiesReportSent,
          );
        }
        if (state is ViewerReacted) {
          AppToast.success(
            context,
            state.removed
                ? appText.storiesViewerReactionRemoved
                : appText.storiesViewerReactionSent,
          );
        }
        if (state is ViewerStoryDeleted) {
          if (deleting) setState(() => deleting = false);
          AppToast.success(context, appText.storiesDeleteDone);
        }
      }
    },
    builder: (context, state) {
      if (state is ViewerFailure) {
        return Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(appText.failureMessage(state.failure)),
                TextButton(
                  onPressed: () =>
                      context.read<ViewerBloc>().add(const ViewerRetried()),
                  child: Text(appText.commonActionRetry),
                ),
              ],
            ),
          ),
        );
      }
      if (state is ViewerUnavailable) {
        return Scaffold(
          appBar: AppBar(),
          body: Center(child: Text(appText.storiesAddUnavailable)),
        );
      }
      if (state is! ViewerReady) {
        // Media is loading: a dark placeholder with the progress row, like the
        // loaded viewer, and a centred spinner.
        return Scaffold(
          backgroundColor: Palette.background,
          body: Semantics(
            label: appText.commonLoading,
            child: SafeArea(
              child: Stack(
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(13, 20, 13, 0),
                    child: LinearProgressIndicator(
                      value: 0,
                      minHeight: 3,
                      color: Colors.white,
                      backgroundColor: Colors.white30,
                    ),
                  ),
                  const Center(child: BusySpinner(size: 32, strokeWidth: 3)),
                ],
              ),
            ),
          ),
        );
      }
      final story = state.story;
      return Scaffold(
        backgroundColor: Palette.background,
        body: GestureDetector(
          onLongPressStart: (_) => hold(() => pressing = true),
          onLongPressEnd: (_) => hold(() => pressing = false),
          onHorizontalDragEnd: (details) {
            final speed = details.primaryVelocity ?? 0;
            if (speed < -180) {
              context.read<ViewerBloc>().add(const ViewerNextRequested());
            }
            if (speed > 180) {
              context.read<ViewerBloc>().add(const ViewerPreviousRequested());
            }
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              videoFailed
                  ? Center(child: Text(appText.storiesViewerMediaError))
                  : StoryMediaView(story: story, video: video),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.center,
                    colors: [Color(0xCC090B18), Colors.transparent],
                  ),
                ),
              ),
              Positioned(
                left: 0,
                top: 80,
                bottom: 80,
                width: MediaQuery.sizeOf(context).width * .32,
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () => context.read<ViewerBloc>().add(
                    const ViewerPreviousRequested(),
                  ),
                ),
              ),
              Positioned(
                right: 0,
                top: 80,
                bottom: 80,
                width: MediaQuery.sizeOf(context).width * .68,
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () => context.read<ViewerBloc>().add(
                    const ViewerNextRequested(),
                  ),
                ),
              ),
              SafeArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(13, 9, 13, 0),
                      child: Row(
                        children: [
                          Expanded(
                            child: RepaintBoundary(
                              child: ValueListenableBuilder<double>(
                                valueListenable: progress,
                                builder: (context, value, _) => _StoryBars(
                                  count: state.group.stories.length,
                                  current: state.frame,
                                  progress: value,
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: appText.storiesViewerClose,
                            onPressed: () => context.pop(),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          MemberAvatar(
                            name: story.author.name,
                            photoUrl: story.author.photoUrl,
                            size: 40,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              state.own
                                  ? appText.storiesViewerOwnLine(
                                      storyStatusLabel(appText, story),
                                    )
                                  : appText.storiesViewerAuthorLine(
                                      storyAgo(appText, story.publishedAt),
                                      story.author.name,
                                    ),
                              style: Styles.quicksand13Bold,
                            ),
                          ),
                          // Own story: Delete sits in the "more" menu at the
                          // top, as in Facebook stories.
                          if (state.own)
                            deleting
                                ? const Padding(
                                    padding: EdgeInsets.all(12),
                                    child: SizedBox.square(
                                      dimension: 24,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    ),
                                  )
                                : IconButton(
                                    key: const ValueKey('story-more-menu'),
                                    tooltip: appText.storiesViewerMoreTooltip,
                                    onPressed: more,
                                    icon: const Icon(Icons.more_horiz),
                                  ),
                          if (!state.own)
                            IconButton(
                              tooltip: appText.storiesViewerReportTooltip,
                              onPressed: report,
                              icon: const Icon(Icons.flag_outlined),
                            ),
                          // The owner reads and replies to comments on her live
                          // story too (as on the website); a pending, rejected or
                          // expired story has no comment thread.
                          if (state.settings.commentsEnabled &&
                              (!state.own ||
                                  story.status == StoryStatus.approved))
                            IconButton(
                              tooltip: appText.storiesViewerCommentsTooltip,
                              onPressed: () async {
                                hold(() => modal = true);
                                await context.push(
                                  AppRoutes.storyCommentsFor(story.id),
                                );
                                if (mounted) hold(() => modal = false);
                              },
                              icon: const Icon(Icons.chat_bubble_outline),
                            ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    // No description block over the story (as in Facebook);
                    // the owner still sees the activity counts.
                    if (state.own)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
                        child: Text(
                          appText.storiesViewerStats(
                            story.engagement.commentCount,
                            story.engagement.reactionCount,
                            story.engagement.viewCount,
                          ),
                          style: Styles.quicksand12.copyWith(
                            color: Palette.muted,
                          ),
                        ),
                      ),
                    if (!state.own && state.settings.reactionsEnabled)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                        // Equal slots: large text scales fit each emoji to its
                        // slot instead of pushing the row off screen.
                        child: Row(
                          children: [
                            for (final emoji in storyReactions)
                              Expanded(
                                child: IconButton(
                                  tooltip: appText.storiesViewerReactTooltip(
                                    emoji,
                                  ),
                                  onPressed: () => context
                                      .read<ViewerBloc>()
                                      .add(ViewerReactionRequested(emoji)),
                                  icon: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      story.reaction == emoji
                                          ? '$emoji✓'
                                          : emoji,
                                      style: Styles.quicksand25,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// One bar per story of the member on screen, like Instagram: stories
/// already played are full, the current one fills up, the rest are empty.
class _StoryBars extends StatelessWidget {
  const _StoryBars({
    required this.count,
    required this.current,
    required this.progress,
  });

  final int count;
  final int current;
  final double progress;

  @override
  Widget build(BuildContext context) => Semantics(
    label: appText.storiesViewerPosition(current + 1, count),
    excludeSemantics: true,
    child: Row(
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                key: ValueKey('story-bar-$i'),
                value: i < current
                    ? 1
                    : i == current
                    ? progress.clamp(0, 1)
                    : 0,
                minHeight: 3,
                color: Colors.white,
                backgroundColor: Colors.white30,
              ),
            ),
          ),
        ],
      ],
    ),
  );
}
