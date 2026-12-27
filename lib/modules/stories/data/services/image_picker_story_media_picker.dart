import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

import '../../../../core/errors/failure.dart';
import '../../../../core/media/image_head_reader.dart';
import '../../../../core/media/image_header.dart';
import '../../domain/entities/story.dart';
import '../../domain/entities/story_media_file.dart';
import '../../domain/services/story_media_picker.dart';

/// Chooses a photo or video from the gallery. Photos are scaled down and
/// re-encoded (max 1600 px, quality 88) as before; the length of a video is
/// read from its metadata. [StoryMediaKind.any] opens one gallery with both
/// photos and videos.
class ImagePickerStoryMediaPicker implements StoryMediaPicker {
  ImagePickerStoryMediaPicker({ImagePicker? picker})
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<StoryMediaFile?> pick(StoryMediaKind kind) async {
    try {
      return await _pick(kind);
    } on Failure {
      rethrow;
    } catch (_) {
      // The gallery could not be opened (permission, platform error).
      throw const Failure(FailureKind.unknown);
    }
  }

  Future<StoryMediaFile?> _pick(StoryMediaKind kind) async {
    final file = switch (kind) {
      StoryMediaKind.video => await _picker.pickVideo(
        source: ImageSource.gallery,
      ),
      StoryMediaKind.photo => await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 88,
      ),
      StoryMediaKind.any => await _picker.pickMedia(
        maxWidth: 1600,
        imageQuality: 88,
      ),
    };
    if (file == null) return null;
    final isVideo = switch (kind) {
      StoryMediaKind.video => true,
      StoryMediaKind.photo => false,
      StoryMediaKind.any => isVideoFile(file.mimeType, file.name),
    };
    return StoryMediaFile(
      path: file.path,
      filename: isVideo
          ? file.name
          : withSniffedExtension(file.name, await readImageHead(file)),
      kind: isVideo ? StoryMedia.video : StoryMedia.image,
      sizeBytes: await file.length(),
      durationSeconds: isVideo ? await _duration(file.path) : null,
    );
  }

  /// Whether a file from the mixed gallery is a video: by its MIME type
  /// when the platform gives one, otherwise by its extension.
  static bool isVideoFile(String? mimeType, String name) {
    if (mimeType != null && mimeType.isNotEmpty) {
      return mimeType.startsWith('video/');
    }
    final dot = name.lastIndexOf('.');
    final extension = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
    return const {
      'mp4',
      'webm',
      'mov',
      'm4v',
      '3gp',
      'mkv',
      'avi',
    }.contains(extension);
  }

  /// The video's length, or null when it cannot be read (the server then
  /// judges it).
  Future<double?> _duration(String path) async {
    final controller = VideoPlayerController.file(File(path));
    try {
      await controller.initialize();
      return controller.value.duration.inMilliseconds / 1000;
    } catch (_) {
      return null;
    } finally {
      await controller.dispose();
    }
  }
}
