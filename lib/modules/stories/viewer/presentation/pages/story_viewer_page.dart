import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';

import '../../../../../core/api/media_auth.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_toast.dart';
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
  double progress = 0;
  bool paused = false;
  bool modal = false;
  bool videoFailed = false;

  /// The app is in the foreground.
  bool resumed = true;

  /// Another route covers the viewer (its tickers are switched off).
  bool covered = false;

  /// Playback (progress and video) is held while the member paused it, a
  /// sheet or page is open over it, the app is in the background, or
  /// another route covers it.
  bool get holding => paused || modal || !resumed || covered;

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
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    load++;
    timer?.cancel();
    timer = null;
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
    progress = 0;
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
      setState(() => progress += .065 / seconds);
      if (progress >= 1) {
        context.read<ViewerBloc>().add(const ViewerNextRequested());
      }
    });
  }

  Future<void> report() async {
    hold(() => modal = true);
    final category = await showModalBottomSheet<StoryReportCategory>(
      context: context,
      backgroundColor: Palette.surface,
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
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(appText.storiesDeleteConfirm),
          ),
        ],
      ),
    );
    if (!mounted) return;
    hold(() => modal = false);
    if (confirmed == true) {
      context.read<ViewerBloc>().add(const ViewerDeleteRequested());
    }
  }

  @override
  Widget build(BuildContext context) => BlocConsumer<ViewerBloc, ViewerState>(
    listener: (context, state) {
      if (state is ViewerFinished) {
        context.pop();
      } else if (state is ViewerReady) {
        if (storyId != state.story.id) {
          unawaited(showStory(state.story));
          startTimer();
        }
        if (state is ViewerActionFailed) {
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
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final story = state.story;
      return Scaffold(
        backgroundColor: Palette.background,
        body: GestureDetector(
          onLongPressStart: (_) => hold(() => paused = true),
          onLongPressEnd: (_) => hold(() => paused = false),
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
                            child: LinearProgressIndicator(
                              value: progress.clamp(0, 1),
                              minHeight: 3,
                              color: Colors.white,
                              backgroundColor: Colors.white30,
                            ),
                          ),
                          IconButton(
                            tooltip: paused
                                ? appText.storiesViewerResume
                                : appText.storiesViewerPause,
                            onPressed: () => hold(() => paused = !paused),
                            icon: Icon(paused ? Icons.play_arrow : Icons.pause),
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
                          if (!state.own)
                            IconButton(
                              tooltip: appText.storiesViewerReportTooltip,
                              onPressed: report,
                              icon: const Icon(Icons.flag_outlined),
                            ),
                          if (!state.own && state.settings.commentsEnabled)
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
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            state.own
                                ? appText.storiesViewerOwnLabel
                                : (story.author.city ?? '').toUpperCase(),
                            style: Styles.quicksand10Bold.copyWith(
                              color: const Color(0xFFE2B9FF),
                              letterSpacing: 1.6,
                            ),
                          ),
                          if (story.caption?.isNotEmpty == true)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                story.caption!,
                                style: Styles.quicksand28Bold.copyWith(
                                  height: 1.15,
                                ),
                              ),
                            ),
                          if (state.own)
                            Text(
                              appText.storiesViewerStats(
                                story.engagement.commentCount,
                                story.engagement.reactionCount,
                                story.engagement.viewCount,
                              ),
                              style: Styles.quicksand12.copyWith(
                                color: Palette.muted,
                              ),
                            ),
                          const SizedBox(height: 22),
                        ],
                      ),
                    ),
                    if (!state.own && state.settings.reactionsEnabled)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            for (final emoji in storyReactions)
                              IconButton(
                                tooltip: appText.storiesViewerReactTooltip(
                                  emoji,
                                ),
                                onPressed: () => context.read<ViewerBloc>().add(
                                  ViewerReactionRequested(emoji),
                                ),
                                icon: Text(
                                  story.reaction == emoji ? '$emoji✓' : emoji,
                                  style: Styles.quicksand25,
                                ),
                              ),
                          ],
                        ),
                      ),
                    if (state.own)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(22, 0, 22, 28),
                        child: OutlinedButton.icon(
                          onPressed: delete,
                          icon: const Icon(Icons.delete_outline),
                          label: Text(appText.storiesDeleteConfirm),
                        ),
                      ),
                  ],
                ),
              ),
              Positioned(
                right: 12,
                bottom: 72,
                child: IconButton(
                  tooltip: appText.storiesViewerShareTooltip,
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(
                        text: appText.storiesViewerShareText(story.author.name),
                      ),
                    );
                    if (context.mounted) {
                      AppToast.info(context, appText.storiesViewerShareCopied);
                    }
                  },
                  icon: const Icon(Icons.share_outlined),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
