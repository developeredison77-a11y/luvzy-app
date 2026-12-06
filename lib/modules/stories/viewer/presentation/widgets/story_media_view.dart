import 'package:flutter/material.dart';

import 'package:video_player/video_player.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/auth_network_image.dart';
import '../../../../../shared/widgets/busy_spinner.dart';
import '../../../domain/entities/story.dart';

/// The story's photo, or its video once it is ready. Photos and videos
/// served by the API carry the member's token.
class StoryMediaView extends StatelessWidget {
  const StoryMediaView({required this.story, this.video, super.key});

  final Story story;

  /// The initialized controller of the story's video, null while it loads.
  final VideoPlayerController? video;

  @override
  Widget build(BuildContext context) {
    if (story.isVideo) {
      final controller = video;
      if (controller == null || !controller.value.isInitialized) {
        return const Center(child: BusySpinner(size: 32, strokeWidth: 3));
      }
      return FittedBox(
        fit: BoxFit.cover,
        clipBehavior: Clip.hardEdge,
        child: SizedBox(
          width: controller.value.size.width,
          height: controller.value.size.height,
          child: VideoPlayer(controller),
        ),
      );
    }
    return AuthNetworkImage(
      url: story.mediaUrl,
      fallbackWhileLoading: true,
      fallback: Center(
        child: Padding(
          padding: const EdgeInsets.all(30),
          child: Text(
            appText.storiesViewerMediaError,
            textAlign: TextAlign.center,
            style: Styles.quicksand14.copyWith(color: Palette.muted),
          ),
        ),
      ),
    );
  }
}
