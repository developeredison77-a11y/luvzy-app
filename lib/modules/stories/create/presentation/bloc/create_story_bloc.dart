import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/story_activity.dart';
import '../../../domain/entities/story_media_check.dart';
import '../../../domain/entities/story_media_file.dart';
import '../../../domain/entities/story_settings.dart';
import '../../../domain/usecases/get_story_settings.dart';
import '../../../domain/usecases/pick_story_media.dart';
import '../../../domain/usecases/report_story_activity.dart';
import '../../../domain/usecases/upload_story.dart';
import 'create_story_event.dart';
import 'create_story_state.dart';

/// Shares a photo or video as a story: choose, check against the server's
/// limits, upload (with retry after a failure). Opened from the stories
/// strip it goes straight to the gallery, like Instagram and Facebook.
class CreateStoryBloc extends Bloc<CreateStoryEvent, CreateStoryState> {
  CreateStoryBloc({
    required GetStorySettings getSettings,
    required PickStoryMedia pickMedia,
    required UploadStory uploadStory,
    required ReportStoryActivity reportActivity,
  }) : _getSettings = getSettings,
       _pickMedia = pickMedia,
       _uploadStory = uploadStory,
       _reportActivity = reportActivity,
       super(const CreateStoryInitial()) {
    on<CreateStoryStarted>(_onStarted);
    on<CreateStoryRetried>(_onStarted);
    on<StoryMediaPickRequested>(_onPick);
    on<StorySubmitted>(_onSubmit);
  }

  final GetStorySettings _getSettings;
  final PickStoryMedia _pickMedia;
  final UploadStory _uploadStory;
  final ReportStoryActivity _reportActivity;

  /// The gallery opens once the settings are in (kept for a retry).
  bool _openGallery = false;

  Future<void> _onStarted(
    CreateStoryEvent event,
    Emitter<CreateStoryState> emit,
  ) async {
    // A second tap on Retry while loading or picking would open a second
    // gallery.
    final now = state;
    if (now is CreateStoryLoading ||
        (now is CreateStoryForm && now.phase != CreateStoryPhase.idle)) {
      return;
    }
    if (event is CreateStoryStarted) _openGallery = event.openGallery;
    emit(const CreateStoryLoading());
    final StorySettings settings;
    try {
      settings = await _getSettings();
    } on Failure catch (failure) {
      emit(CreateStoryFailure(failure));
      return;
    }
    if (!settings.enabled) {
      emit(const CreateStoryUnavailable(StoryUnavailableReason.disabled));
    } else if (!settings.eligible) {
      emit(const CreateStoryUnavailable(StoryUnavailableReason.notEligible));
    } else if (_openGallery) {
      await _pickInto(
        CreateStoryForm(settings: settings),
        StoryMediaKind.any,
        emit,
        closeOnBackOut: true,
      );
    } else {
      emit(CreateStoryForm(settings: settings));
    }
  }

  Future<void> _onPick(
    StoryMediaPickRequested event,
    Emitter<CreateStoryState> emit,
  ) async {
    final start = state;
    if (start is! CreateStoryForm || start.phase != CreateStoryPhase.idle) {
      return;
    }
    await _pickInto(start, event.kind, emit);
  }

  /// Opens the picker over [start]. Backing out keeps [start], or closes the
  /// page when [closeOnBackOut] and nothing was chosen yet.
  Future<void> _pickInto(
    CreateStoryForm start,
    StoryMediaKind kind,
    Emitter<CreateStoryState> emit, {
    bool closeOnBackOut = false,
  }) async {
    emit(
      CreateStoryForm(
        settings: start.settings,
        media: start.media,
        issue: start.issue,
        phase: CreateStoryPhase.picking,
      ),
    );
    try {
      final file = await _pickMedia(kind);
      if (file == null) {
        if (closeOnBackOut && start.media == null) {
          emit(const CreateStoryCancelled());
          return;
        }
        // Backed out: nothing changed.
        emit(
          CreateStoryForm(
            settings: start.settings,
            media: start.media,
            issue: start.issue,
          ),
        );
        return;
      }
      final issue = StoryMediaCheck.validate(file, start.settings);
      emit(
        CreateStoryForm(
          settings: start.settings,
          // A refused file keeps the one already chosen.
          media: issue == null ? file : start.media,
          issue: issue,
        ),
      );
    } on Failure catch (failure) {
      emit(
        CreateStoryForm(
          settings: start.settings,
          media: start.media,
          issue: start.issue,
          failure: failure,
        ),
      );
    }
  }

  Future<void> _onSubmit(
    StorySubmitted event,
    Emitter<CreateStoryState> emit,
  ) async {
    final start = state;
    final media = start is CreateStoryForm ? start.media : null;
    if (start is! CreateStoryForm || media == null || !start.canSubmit) return;
    emit(
      CreateStoryForm(
        settings: start.settings,
        media: media,
        phase: CreateStoryPhase.uploading,
      ),
    );
    try {
      var lastPercent = 0;
      final result = await _uploadStory(
        media,
        caption: event.caption,
        onProgress: (fraction) {
          final percent = (fraction * 100).floor();
          if (emit.isDone || percent <= lastPercent) return;
          lastPercent = percent;
          emit(
            CreateStoryForm(
              settings: start.settings,
              media: media,
              phase: CreateStoryPhase.uploading,
              uploadProgress: percent / 100,
            ),
          );
        },
      );
      _reportActivity(StoryPublished(result.story.id));
      emit(CreateStoryPublished(result));
    } on Failure catch (failure) {
      emit(
        CreateStoryForm(
          settings: start.settings,
          media: media,
          failure: failure,
          uploadFailed: true,
        ),
      );
    }
  }
}
