import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:video_player/video_player.dart';

import '../../../../../core/api/media_auth.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../injection_container.dart';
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
import '../../../presentation/story_profile_tap.dart';
import '../../../viewers/presentation/bloc/story_viewers_bloc.dart';
import '../../../viewers/presentation/bloc/story_viewers_event.dart';
import '../../../viewers/presentation/widgets/story_viewers_sheet.dart';
import '../bloc/viewer_bloc.dart';
import '../bloc/viewer_event.dart';
import '../bloc/viewer_state.dart';
import '../widgets/story_media_view.dart';

class StoryViewerPage extends StatefulWidget {
  const StoryViewerPage({this.viewersBloc, super.key});

  /// Makes the viewers sheet's bloc; the app's container when null.
  final StoryViewersBloc Function()? viewersBloc;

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

  /// The reaction strip beside the React button is open.
  bool picking = false;

  /// The app is in the foreground.
  bool resumed = true;

  /// Another route covers the viewer (its tickers are switched off).
  bool covered = false;

  /// Playback (progress and video) is held while the member presses and holds
  /// the story, a sheet, page or the reaction strip is open over it, the app
  /// is in the background, or another route covers it.
  bool get holding => pressing || modal || picking || !resumed || covered;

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
    picking = false;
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
    hold(() {
      modal = true;
      picking = false;
    });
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
    hold(() {
      modal = true;
      picking = false;
    });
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

  Future<void> openProfile(int memberId) async {
    hold(() {
      modal = true;
      picking = false;
    });
    await context.push(AppRoutes.memberProfileFullFor(memberId));
    if (mounted) hold(() => modal = false);
  }

  /// The "more" sheet of someone else's story: Report.
  Future<void> viewerMenu() async {
    hold(() {
      modal = true;
      picking = false;
    });
    final chosen = await showModalBottomSheet<bool>(
      context: context,
      builder: (context) => SafeArea(
        child: ListTile(
          leading: const Icon(Icons.flag_outlined, color: Palette.gold),
          title: Text(appText.storiesReportMenuItem),
          onTap: () => Navigator.pop(context, true),
        ),
      ),
    );
    if (!mounted) return;
    hold(() => modal = false);
    if (chosen == true) await report();
  }

  /// The members who viewed the member's own [story].
  Future<void> openViewers(Story story) async {
    hold(() {
      modal = true;
      picking = false;
    });
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => BlocProvider(
        create: (_) =>
            (widget.viewersBloc?.call() ?? sl<StoryViewersBloc>())
              ..add(StoryViewersStarted(story.id)),
        child: const StoryViewersSheet(),
      ),
    );
    if (mounted) hold(() => modal = false);
  }

  Future<void> openComments(Story story) async {
    hold(() {
      modal = true;
      picking = false;
    });
    await context.push(AppRoutes.storyCommentsFor(story.id));
    if (mounted) hold(() => modal = false);
  }

  void react(String emoji) {
    hold(() => picking = false);
    context.read<ViewerBloc>().add(ViewerReactionRequested(emoji));
  }

  Future<void> delete() async {
    hold(() {
      modal = true;
      picking = false;
    });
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
      final engagement = story.engagement;
      final canComment =
          state.settings.commentsEnabled &&
          (!state.own || story.status == StoryStatus.approved);
      return PopScope(
        // Back closes the reaction strip first, then the viewer.
        canPop: !picking,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && picking) hold(() => picking = false);
        },
        child: Scaffold(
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
                // Bottom shade so the author line and the action rail read on
                // bright media (as in Reels).
                const Align(
                  alignment: Alignment.bottomCenter,
                  child: FractionallySizedBox(
                    widthFactor: 1,
                    heightFactor: .45,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [Color(0xB3090B18), Colors.transparent],
                        ),
                      ),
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
                // While the reaction strip is open, a tap outside the strip
                // and the controls closes it (and does not change story).
                if (picking)
                  Positioned.fill(
                    child: GestureDetector(
                      key: const ValueKey('story-react-barrier'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => hold(() => picking = false),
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
                      const Spacer(),
                      // Reels layout: author bottom left, actions stacked on
                      // the right. No caption over the story (as before).
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 8, 16),
                        child: Stack(
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.only(bottom: 14),
                                    child: StoryProfileTap(
                                      name: story.author.name,
                                      onTap: state.own
                                          ? null
                                          : () => openProfile(story.author.id),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          MemberAvatar(
                                            name: story.author.name,
                                            photoUrl: story.author.photoUrl,
                                            size: 40,
                                          ),
                                          const SizedBox(width: 9),
                                          Flexible(
                                            child: Text(
                                              state.own
                                                  ? appText
                                                        .storiesViewerOwnLine(
                                                          storyStatusLabel(
                                                            appText,
                                                            story,
                                                          ),
                                                        )
                                                  : appText
                                                        .storiesViewerAuthorLine(
                                                          storyAgo(
                                                            appText,
                                                            story.publishedAt,
                                                          ),
                                                          story.author.name,
                                                        ),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: Styles.quicksand13Bold
                                                  .copyWith(
                                                    shadows: _railShadows,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (state.own) ...[
                                      // The owner sees the activity counts;
                                      // the eye opens the list of viewers.
                                      _RailAction(
                                        key: const ValueKey('story-views'),
                                        // A removed story has no viewers list
                                        // (the server answers 404).
                                        tooltip:
                                            story.status == StoryStatus.removed
                                            ? null
                                            : appText.storiesViewersTooltip,
                                        onPressed:
                                            story.status == StoryStatus.removed
                                            ? null
                                            : () => openViewers(story),
                                        icon: const Icon(
                                          Icons.visibility_outlined,
                                        ),
                                        count: engagement.viewCount,
                                      ),
                                      Semantics(
                                        label: appText.storiesViewerStats(
                                          engagement.commentCount,
                                          engagement.reactionCount,
                                          engagement.viewCount,
                                        ),
                                        excludeSemantics: true,
                                        child: _RailAction(
                                          key: const ValueKey(
                                            'story-reactions',
                                          ),
                                          icon: const Icon(
                                            Icons.favorite_border,
                                          ),
                                          count: engagement.reactionCount,
                                        ),
                                      ),
                                    ],
                                    if (!state.own &&
                                        state.settings.reactionsEnabled)
                                      _RailAction(
                                        key: const ValueKey('story-react'),
                                        tooltip: appText.storiesViewerReactOpen,
                                        onPressed: () =>
                                            hold(() => picking = !picking),
                                        icon: story.reaction == null
                                            ? const Icon(Icons.favorite_border)
                                            : story.reaction ==
                                                  storyReactions.first
                                            ? const Icon(
                                                Icons.favorite,
                                                color: Colors.red,
                                              )
                                            : FittedBox(
                                                child: Text(
                                                  story.reaction!,
                                                  style: Styles.quicksand25,
                                                ),
                                              ),
                                        count: engagement.reactionCount,
                                      ),
                                    // The owner reads and replies to comments on
                                    // her live story too (as on the website); a
                                    // pending, rejected or expired story has no
                                    // comment thread.
                                    if (canComment)
                                      _RailAction(
                                        key: const ValueKey('story-comments'),
                                        tooltip: appText
                                            .storiesViewerCommentsTooltip,
                                        onPressed: () => openComments(story),
                                        icon: const Icon(
                                          Icons.mode_comment_outlined,
                                        ),
                                        count: engagement.commentCount,
                                      ),
                                    // Someone else's story: Report sits in the
                                    // "more" menu.
                                    if (!state.own)
                                      _RailAction(
                                        key: const ValueKey(
                                          'story-viewer-menu',
                                        ),
                                        tooltip:
                                            appText.storiesViewerMoreTooltip,
                                        onPressed: viewerMenu,
                                        icon: const Icon(Icons.more_vert),
                                      ),
                                    // Own story: Delete sits in the "more" menu.
                                    if (state.own)
                                      deleting
                                          ? const Padding(
                                              padding: EdgeInsets.fromLTRB(
                                                12,
                                                12,
                                                12,
                                                26,
                                              ),
                                              child: SizedBox.square(
                                                dimension: 24,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      color: Colors.white,
                                                    ),
                                              ),
                                            )
                                          : _RailAction(
                                              key: const ValueKey(
                                                'story-more-menu',
                                              ),
                                              tooltip: appText
                                                  .storiesViewerMoreTooltip,
                                              onPressed: more,
                                              icon: const Icon(Icons.more_vert),
                                            ),
                                  ],
                                ),
                              ],
                            ),
                            // The strip opens to the left of the React
                            // button, the top item of a viewer's rail.
                            if (picking)
                              Positioned(
                                top: 2,
                                right: 54,
                                child: _ReactionStrip(
                                  maxWidth:
                                      MediaQuery.sizeOf(context).width - 96,
                                  selected: story.reaction,
                                  onSelected: react,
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
        ),
      );
    },
  );
}

const _railShadows = [Shadow(blurRadius: 6, color: Colors.black54)];

/// One action in the right-hand rail (Reels style): an icon button with its
/// count underneath. Without [onPressed] it only shows the count.
class _RailAction extends StatelessWidget {
  const _RailAction({
    super.key,
    required this.icon,
    this.count,
    this.tooltip,
    this.onPressed,
  });

  final Widget icon;
  final int? count;
  final String? tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = IconThemeData(
      color: Colors.white,
      size: 30,
      shadows: _railShadows,
    );
    final button = onPressed == null
        ? SizedBox.square(
            dimension: 48,
            child: Center(
              child: IconTheme.merge(
                data: theme,
                child: SizedBox.square(dimension: 30, child: icon),
              ),
            ),
          )
        : IconButton(
            tooltip: tooltip,
            onPressed: onPressed,
            iconSize: 30,
            color: Colors.white,
            icon: IconTheme.merge(
              data: theme,
              child: SizedBox.square(dimension: 30, child: icon),
            ),
          );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          button,
          if (count != null)
            Text(
              NumberFormat.compact(locale: 'en').format(count),
              style: Styles.quicksand12.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                shadows: _railShadows,
              ),
            ),
        ],
      ),
    );
  }
}

/// The six reactions in a pill beside the React button. Large text scales
/// shrink the strip to fit instead of pushing it off screen.
class _ReactionStrip extends StatelessWidget {
  const _ReactionStrip({
    required this.maxWidth,
    required this.selected,
    required this.onSelected,
  });

  final double maxWidth;
  final String? selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(maxWidth: maxWidth),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Palette.surface2,
          borderRadius: BorderRadius.circular(28),
          boxShadow: const [BoxShadow(blurRadius: 12, color: Colors.black45)],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final emoji in storyReactions)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: appText.storiesViewerReactTooltip(emoji),
                  onPressed: () => onSelected(emoji),
                  icon: Text(
                    selected == emoji ? '$emoji✓' : emoji,
                    style: Styles.quicksand25,
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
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
