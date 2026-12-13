import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/busy_spinner.dart';
import '../../../domain/entities/story.dart';
import '../../../domain/entities/story_media_file.dart';

/// The chosen photo or video, edge to edge as it will look in the story
/// viewer. Fills its parent. Videos show their first frame (muted) with a
/// play overlay and a duration badge.
class StoryMediaPreview extends StatelessWidget {
  const StoryMediaPreview({required this.media, super.key});

  final StoryMediaFile media;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.of(context).surface,
    child: media.kind == StoryMedia.video
        ? _VideoPreview(key: ValueKey(media.path), media: media)
        : Image.file(
            File(media.path),
            key: ValueKey(media.path),
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            errorBuilder: (context, _, _) =>
                _Placeholder(icon: Icons.image_outlined, label: media.filename),
          ),
  );
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 40, color: Palette.violet),
          const SizedBox(height: 8),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: Styles.quicksand13.copyWith(
              color: AppColors.of(context).textMuted,
            ),
          ),
        ],
      ),
    ),
  );
}

class _VideoPreview extends StatefulWidget {
  const _VideoPreview({required this.media, super.key});

  final StoryMediaFile media;

  @override
  State<_VideoPreview> createState() => _VideoPreviewState();
}

class _VideoPreviewState extends State<_VideoPreview> {
  VideoPlayerController? controller;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  Future<void> _open() async {
    final next = VideoPlayerController.file(File(widget.media.path));
    controller = next;
    try {
      await next.initialize();
      await next.setVolume(0);
      await next.setLooping(true);
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  void dispose() {
    controller?.removeListener(_refresh);
    unawaited(controller?.dispose());
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _toggle() {
    final video = controller;
    if (video == null || !video.value.isInitialized) return;
    video.removeListener(_refresh);
    video.addListener(_refresh);
    unawaited(video.value.isPlaying ? video.pause() : video.play());
    setState(() {});
  }

  String _clock(Duration length) {
    final minutes = length.inMinutes;
    final seconds = (length.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final video = controller;
    final ready = video != null && video.value.isInitialized && !failed;
    final seconds = widget.media.durationSeconds;
    final length = seconds != null
        ? Duration(milliseconds: (seconds * 1000).round())
        : (ready ? video.value.duration : null);
    final playing = ready && video.value.isPlaying;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (ready)
          FittedBox(
            fit: BoxFit.cover,
            clipBehavior: Clip.hardEdge,
            child: SizedBox(
              width: video.value.size.width,
              height: video.value.size.height,
              child: VideoPlayer(video),
            ),
          )
        else if (failed)
          _Placeholder(
            icon: Icons.videocam_outlined,
            label: appText.storiesAddVideoUnavailable,
          )
        else
          const Center(child: BusySpinner(size: 28, color: Palette.violet)),
        if (ready)
          Center(
            child: Semantics(
              button: true,
              label: playing
                  ? appText.storiesAddPausePreview
                  : appText.storiesAddPlayPreview,
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _toggle,
                child: AnimatedOpacity(
                  opacity: playing ? 0 : 1,
                  duration: const Duration(milliseconds: 180),
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Palette.black.withValues(alpha: .55),
                      border: Border.all(color: Glass.border),
                    ),
                    child: Icon(
                      playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      size: 32,
                      color: Palette.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (length != null)
          PositionedDirectional(
            start: 10,
            bottom: 10,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Palette.black.withValues(alpha: .55),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Glass.hairline),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                child: Text(
                  _clock(length),
                  style: Styles.quicksand12Medium.copyWith(
                    color: Palette.white,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
