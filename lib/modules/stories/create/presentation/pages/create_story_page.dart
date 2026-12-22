import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/app_dimens.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/busy_back_guard.dart';
import '../../../../../shared/widgets/busy_spinner.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/glass/glass_icon_badge.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/unsaved_changes_guard.dart';
import '../../../domain/entities/story_media_check.dart';
import '../../../domain/entities/story_media_file.dart';
import '../../../domain/entities/story_settings.dart';
import '../bloc/create_story_bloc.dart';
import '../bloc/create_story_event.dart';
import '../bloc/create_story_state.dart';
import '../widgets/story_media_preview.dart';

/// Shares a story the Instagram / Facebook way: the gallery opens straight
/// away, the chosen photo or video fills the screen, and Share sits under
/// it (no caption). Backing out of the gallery closes the page.
class CreateStoryPage extends StatefulWidget {
  const CreateStoryPage({super.key});

  @override
  State<CreateStoryPage> createState() => _CreateStoryPageState();
}

class _CreateStoryPageState extends State<CreateStoryPage> {
  void _leave(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.home);
    }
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
            _leave(context);
          } else if (state is CreateStoryCancelled) {
            _leave(context);
          } else if (state is CreateStoryForm && state.failure != null) {
            // A message about the file shows by the file.
            if (!_hasFieldError(state)) {
              AppToast.error(context, appText.failureMessage(state.failure!));
            }
          }
        },
        builder: (context, state) {
          Future<void> close() async {
            if (!await Navigator.maybePop(context) && context.mounted) {
              _leave(context);
            }
          }

          final uploading =
              state is CreateStoryForm &&
              state.phase == CreateStoryPhase.uploading;
          // A chosen file is unsaved until it is shared.
          final dirty =
              state is CreateStoryForm && state.media != null && !uploading;
          // System back cannot leave mid-upload either (like Close).
          return BusyBackGuard(
            busy: uploading,
            child: UnsavedChangesGuard(
              dirty: dirty,
              onDiscard: () => _leave(context),
              child: Scaffold(
                backgroundColor: Palette.background,
                body: SafeArea(
                  child: switch (state) {
                    CreateStoryForm(:final media?) => _Composer(
                      state: state,
                      media: media,
                      onClose: close,
                    ),
                    CreateStoryForm(phase: CreateStoryPhase.picking) => _Frame(
                      onClose: close,
                      child: const BusySpinner(size: 28, color: Palette.violet),
                    ),
                    CreateStoryForm() => _Frame(
                      onClose: close,
                      child: _ChooseCard(state: state),
                    ),
                    CreateStoryFailure(:final failure) => _Frame(
                      onClose: close,
                      child: ErrorNote(
                        title: appText.storiesSectionUnavailableTitle,
                        message: appText.failureMessage(failure),
                        onRetry: () => context.read<CreateStoryBloc>().add(
                          const CreateStoryRetried(),
                        ),
                      ),
                    ),
                    CreateStoryUnavailable() => _Frame(
                      onClose: close,
                      child: Text(
                        appText.storiesAddUnavailable,
                        textAlign: TextAlign.center,
                        style: Styles.quicksand14.copyWith(
                          color: AppColors.of(context).textMuted,
                        ),
                      ),
                    ),
                    _ => _Frame(
                      onClose: close,
                      child: const BusySpinner(size: 28, color: Palette.violet),
                    ),
                  },
                ),
              ),
            ),
          );
        },
      );
}

/// The server refused the upload with a message about the file itself.
bool _hasFieldError(CreateStoryForm state) =>
    state.uploadFailed && state.failure?.fieldError('media') != null;

void _openGallery(BuildContext context) => context.read<CreateStoryBloc>().add(
  const StoryMediaPickRequested(StoryMediaKind.any),
);

/// A dark full-screen frame with the close button, for every state without
/// a chosen file.
class _Frame extends StatelessWidget {
  const _Frame({required this.onClose, required this.child});

  final VoidCallback onClose;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppDimens.pagePadding,
            64,
            AppDimens.pagePadding,
            AppDimens.pagePadding,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppDimens.maxContentWidth,
            ),
            child: child,
          ),
        ),
      ),
      PositionedDirectional(
        top: 8,
        start: 8,
        child: _GlassIconButton(
          icon: Icons.close_rounded,
          tooltip: appText.commonActionClose,
          onPressed: onClose,
        ),
      ),
    ],
  );
}

/// Shown when the gallery was closed after a refused file or an error: what
/// the server accepts and one button back to the gallery.
class _ChooseCard extends StatelessWidget {
  const _ChooseCard({required this.state});

  final CreateStoryForm state;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final settings = state.settings;
    final issue = state.issue;
    final limits = _limits(settings);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      decoration: Glass.decoration(radius: AppDimens.radius),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(
            child: GlassIconBadge(
              icon: Icons.add_photo_alternate_outlined,
              size: 72,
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
          if (issue != null) ...[
            const SizedBox(height: 14),
            _Notice(message: _issueText(issue)),
          ],
          const SizedBox(height: 22),
          GradientButton(
            label: appText.storiesAddChooseGallery,
            icon: Icons.photo_library_outlined,
            onPressed: state.phase == CreateStoryPhase.idle
                ? () => _openGallery(context)
                : null,
          ),
        ],
      ),
    );
  }

  static List<String> _limits(StorySettings settings) {
    final photo = settings.maxImageBytes;
    final video = settings.maxVideoBytes;
    final seconds = settings.maxVideoSeconds;
    return [
      if (photo != null) appText.storiesAddLimitPhoto(_megabytes(photo)),
      if (video != null) appText.storiesAddLimitVideo(_megabytes(video)),
      if (seconds != null) appText.storiesAddLimitSeconds(seconds),
    ];
  }
}

/// A byte count as the server's limits read: "2 MB", "1.5 MB".
String _megabytes(int bytes) {
  final value = bytes / (1024 * 1024);
  final text = value >= 10 || value == value.roundToDouble()
      ? value.round().toString()
      : value.toStringAsFixed(1);
  return '$text MB';
}

/// Why a file was refused, with the server's own limit.
String _issueText(StoryMediaIssue issue) {
  final limit = issue.limit;
  return switch (issue.problem) {
    StoryMediaProblem.imageTooLarge when limit != null =>
      appText.storiesAddPhotoTooLarge(_megabytes(limit)),
    StoryMediaProblem.videoTooLarge when limit != null =>
      appText.storiesAddVideoTooLarge(_megabytes(limit)),
    _ => appText.errorsValidation,
  };
}

/// The chosen file edge to edge with Close and Change over it, then Share.
class _Composer extends StatelessWidget {
  const _Composer({
    required this.state,
    required this.media,
    required this.onClose,
  });

  final CreateStoryForm state;
  final StoryMediaFile media;
  final VoidCallback onClose;

  bool get _uploading => state.phase == CreateStoryPhase.uploading;
  bool get _idle => state.phase == CreateStoryPhase.idle;

  void _share(BuildContext context) {
    // Stories have no caption (as in Facebook stories).
    context.read<CreateStoryBloc>().add(const StorySubmitted(''));
  }

  @override
  Widget build(BuildContext context) {
    final failure = state.failure;
    const radius = BorderRadius.all(Radius.circular(24));
    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
            // The glow sits outside the clip.
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                boxShadow: Glass.glow(alpha: .25, blur: 22),
              ),
              child: ClipRRect(
                borderRadius: radius,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    StoryMediaPreview(media: media),
                    // Keeps the buttons readable over a bright picture.
                    IgnorePointer(
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: Container(
                          height: 110,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Palette.black.withValues(alpha: .5),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    PositionedDirectional(
                      top: 6,
                      start: 6,
                      child: _GlassIconButton(
                        icon: Icons.close_rounded,
                        tooltip: appText.commonActionClose,
                        onPressed: _uploading ? null : onClose,
                      ),
                    ),
                    PositionedDirectional(
                      top: 10,
                      end: 10,
                      child: _GlassChip(
                        icon: Icons.photo_library_outlined,
                        label: appText.storiesAddChange,
                        onTap: _idle ? () => _openGallery(context) : null,
                      ),
                    ),
                    const IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: radius,
                          border: Border.fromBorderSide(
                            BorderSide(color: Glass.border),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppDimens.maxContentWidth,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (state.issue case final issue?) ...[
                    _Notice(message: _issueText(issue)),
                    const SizedBox(height: 10),
                  ],
                  if (_uploading) ...[
                    _UploadProgress(progress: state.uploadProgress),
                    const SizedBox(height: 12),
                  ],
                  if (state.uploadFailed && failure != null && _idle) ...[
                    if (failure.fieldError('media') case final mediaError?)
                      // The file itself was refused: change it to try again.
                      _Notice(message: mediaError)
                    else
                      _Notice(
                        message: appText.failureMessage(failure),
                        onRetry: () => _share(context),
                      ),
                    const SizedBox(height: 10),
                  ],
                  GradientButton(
                    label: appText.storiesAddShare,
                    icon: Icons.send_rounded,
                    busy: _uploading,
                    busyLabel: appText.storiesAddSharing,
                    onPressed: state.canSubmit ? () => _share(context) : null,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A round translucent icon button that stays readable over any picture.
class _GlassIconButton extends StatelessWidget {
  const _GlassIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onPressed,
    icon: Icon(icon, size: 22),
    style: IconButton.styleFrom(
      foregroundColor: Palette.white,
      disabledForegroundColor: Palette.white.withValues(alpha: .4),
      backgroundColor: Glass.pillFill,
      disabledBackgroundColor: Glass.pillFill,
      side: const BorderSide(color: Glass.border),
      fixedSize: const Size.square(44),
    ),
  );
}

/// A small translucent pill button over the picture.
class _GlassChip extends StatelessWidget {
  const _GlassChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    label: label,
    excludeSemantics: true,
    child: AnimatedOpacity(
      opacity: onTap == null ? .5 : 1,
      duration: const Duration(milliseconds: 180),
      child: Material(
        color: Glass.pillFill,
        shape: const StadiumBorder(side: BorderSide(color: Glass.border)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 18, color: Palette.white),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: Styles.quicksand13Medium.copyWith(
                      color: Palette.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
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

/// An inline problem, with Retry when there is one.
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
