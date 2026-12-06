import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/app_dimens.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/busy_spinner.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../domain/entities/story.dart';
import '../../../domain/entities/story_media_check.dart';
import '../../../domain/entities/story_media_file.dart';
import '../../../domain/entities/story_settings.dart';
import '../bloc/create_story_bloc.dart';
import '../bloc/create_story_event.dart';
import '../bloc/create_story_state.dart';
import '../widgets/story_media_preview.dart';

class CreateStoryPage extends StatefulWidget {
  const CreateStoryPage({super.key});

  @override
  State<CreateStoryPage> createState() => _CreateStoryPageState();
}

class _CreateStoryPageState extends State<CreateStoryPage> {
  final caption = TextEditingController();

  @override
  void dispose() {
    caption.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<CreateStoryBloc, CreateStoryState>(
        listener: (context, state) {
          if (state is CreateStoryPublished) {
            AppToast.success(
              context,
              state.result.pendingReview
                  ? appText.storiesAddSubmitted
                  : appText.storiesAddLive,
            );
            context.pop();
          } else if (state is CreateStoryForm && state.failure != null) {
            AppToast.error(context, appText.failureMessage(state.failure!));
          }
        },
        builder: (context, state) => Scaffold(
          appBar: AppBar(title: Text(appText.storiesAddCaptionTitle)),
          body: switch (state) {
            CreateStoryFailure(:final failure) => Padding(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: ErrorNote(
                  title: appText.storiesSectionUnavailableTitle,
                  message: appText.failureMessage(failure),
                  onRetry: () => context.read<CreateStoryBloc>().add(
                    const CreateStoryRetried(),
                  ),
                ),
              ),
            ),
            CreateStoryUnavailable() => Center(
              child: Text(
                appText.storiesAddUnavailable,
                style: Styles.quicksand14.copyWith(
                  color: AppColors.of(context).textMuted,
                ),
              ),
            ),
            CreateStoryForm() => _FormView(state: state, caption: caption),
            _ => const Center(
              child: BusySpinner(size: 28, color: Palette.violet),
            ),
          },
        ),
      );
}

class _FormView extends StatelessWidget {
  const _FormView({required this.state, required this.caption});

  final CreateStoryForm state;
  final TextEditingController caption;

  bool get _uploading => state.phase == CreateStoryPhase.uploading;

  void _pick(BuildContext context, StoryMediaKind kind) =>
      context.read<CreateStoryBloc>().add(StoryMediaPickRequested(kind));

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final media = state.media;
    final issue = state.issue;
    final failure = state.failure;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.all(AppDimens.pagePadding),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppDimens.maxContentWidth,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: media == null
                          ? _DropArea(
                              key: const ValueKey('empty'),
                              settings: state.settings,
                              enabled: state.phase == CreateStoryPhase.idle,
                              onPick: (kind) => _pick(context, kind),
                            )
                          : StoryMediaPreview(
                              key: const ValueKey('preview'),
                              media: media,
                              enabled: state.phase == CreateStoryPhase.idle,
                              onReplace: () => _pick(
                                context,
                                media.kind == StoryMedia.video
                                    ? StoryMediaKind.video
                                    : StoryMediaKind.photo,
                              ),
                              onRemove: () => context
                                  .read<CreateStoryBloc>()
                                  .add(const StoryMediaCleared()),
                            ),
                    ),
                    if (issue != null) ...[
                      const SizedBox(height: 12),
                      _Notice(message: _issue(issue)),
                    ],
                    if (_uploading) ...[
                      const SizedBox(height: 16),
                      _UploadProgress(progress: state.uploadProgress),
                    ],
                    if (state.uploadFailed &&
                        failure != null &&
                        state.phase == CreateStoryPhase.idle) ...[
                      const SizedBox(height: 12),
                      _Notice(
                        message: appText.failureMessage(failure),
                        onRetry: () => context.read<CreateStoryBloc>().add(
                          StorySubmitted(caption.text),
                        ),
                      ),
                    ],
                    if (media != null) ...[
                      const SizedBox(height: 16),
                      TextField(
                        controller: caption,
                        enabled: !_uploading,
                        maxLength: storyCaptionLimit,
                        minLines: 1,
                        maxLines: 4,
                        textCapitalization: TextCapitalization.sentences,
                        style: Styles.quicksand15.copyWith(
                          color: colors.textPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText: appText.storiesAddCaptionHint,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.background,
            border: Border(top: BorderSide(color: colors.divider)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(
                AppDimens.pagePadding,
              ).copyWith(top: 12, bottom: 12),
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppDimens.maxContentWidth,
                  ),
                  child: GradientButton(
                    label: appText.storiesAddShare,
                    busy: _uploading,
                    busyLabel: appText.storiesAddSharing,
                    onPressed: state.canSubmit
                        ? () => context.read<CreateStoryBloc>().add(
                            StorySubmitted(caption.text),
                          )
                        : null,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _issue(StoryMediaIssue issue) => switch (issue.problem) {
    StoryMediaProblem.imageTooLarge => appText.storiesAddPhotoTooLarge,
    StoryMediaProblem.videoTooLarge => appText.storiesAddVideoTooLarge,
    _ => appText.errorsValidation,
  };
}

/// The empty state: one large drop area with the two choices and what the
/// server accepts.
class _DropArea extends StatelessWidget {
  const _DropArea({
    required this.settings,
    required this.enabled,
    required this.onPick,
    super.key,
  });

  final StorySettings settings;
  final bool enabled;
  final ValueChanged<StoryMediaKind> onPick;

  static String _megabytes(int bytes) {
    final value = bytes / (1024 * 1024);
    final text = value >= 10 || value == value.roundToDouble()
        ? value.round().toString()
        : value.toStringAsFixed(1);
    return '$text MB';
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final photo = settings.maxImageBytes;
    final video = settings.maxVideoBytes;
    final seconds = settings.maxVideoSeconds;
    final limits = [
      if (photo != null) appText.storiesAddLimitPhoto(_megabytes(photo)),
      if (video != null) appText.storiesAddLimitVideo(_megabytes(video)),
      if (seconds != null) appText.storiesAddLimitSeconds(seconds),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppDimens.radius),
        border: Border.all(color: colors.fieldBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Palette.violet.withValues(alpha: .14),
            ),
            child: const Icon(
              Icons.add_photo_alternate_outlined,
              size: 34,
              color: Palette.violet,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            appText.storiesAddDropTitle,
            textAlign: TextAlign.center,
            style: Styles.quicksand17Bold.copyWith(color: colors.textPrimary),
          ),
          const SizedBox(height: 6),
          Text(
            appText.storiesAddTypesHint,
            textAlign: TextAlign.center,
            style: Styles.quicksand13.copyWith(color: colors.textMuted),
          ),
          if (limits.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              limits.join(' · '),
              textAlign: TextAlign.center,
              style: Styles.quicksand12.copyWith(color: colors.textDim),
            ),
          ],
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: AppOutlineButton(
                  label: appText.storiesAddPhoto,
                  icon: Icons.image_outlined,
                  onPressed: enabled
                      ? () => onPick(StoryMediaKind.photo)
                      : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppOutlineButton(
                  label: appText.storiesAddVideo,
                  icon: Icons.videocam_outlined,
                  onPressed: enabled
                      ? () => onPick(StoryMediaKind.video)
                      : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Determinate while the file is sent, indeterminate once the server is
/// processing it.
class _UploadProgress extends StatelessWidget {
  const _UploadProgress({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final sending = progress < 1;
    final label = sending
        ? appText.storiesAddUploading((progress * 100).floor())
        : appText.storiesAddProcessing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: sending ? progress : null,
            minHeight: 6,
            color: Palette.violet,
            backgroundColor: colors.fieldBorder,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          textAlign: TextAlign.center,
          style: Styles.quicksand13Medium.copyWith(color: colors.textMuted),
        ),
      ],
    );
  }
}

/// An inline problem under the preview, with Retry when there is one.
class _Notice extends StatelessWidget {
  const _Notice({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 8, 10),
    decoration: BoxDecoration(
      color: Palette.danger.withValues(alpha: .1),
      borderRadius: BorderRadius.circular(AppDimens.fieldRadius),
      border: Border.all(color: Palette.danger.withValues(alpha: .4)),
    ),
    child: Row(
      children: [
        const Icon(
          Icons.error_outline_rounded,
          size: 18,
          color: Palette.danger,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            message,
            style: Styles.quicksand13.copyWith(color: Palette.danger),
          ),
        ),
        if (onRetry != null)
          TextButton(
            onPressed: onRetry,
            child: Text(
              appText.commonActionRetry,
              style: Styles.quicksand13Medium.copyWith(color: Palette.white),
            ),
          ),
      ],
    ),
  );
}
