import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/page_failure.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/busy_spinner.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../domain/entities/story.dart';
import '../../../presentation/story_labels.dart';
import '../bloc/mine_bloc.dart';
import '../bloc/mine_event.dart';
import '../bloc/mine_state.dart';
import '../widgets/mine_placeholders.dart';

class MyStoriesPage extends StatelessWidget {
  const MyStoriesPage({super.key});
  @override
  Widget build(BuildContext context) => BlocConsumer<MineBloc, MineState>(
    listener: (context, state) {
      if (state is MineDeleteFailed) {
        AppToast.error(context, appText.failureMessage(state.failure));
      }
      if (state is MineStoryDeleted) {
        AppToast.success(context, appText.storiesDeleteDone);
      }
    },
    builder: (context, state) => Scaffold(
      appBar: AppBar(
        title: Text(appText.storiesTileYours),
        actions: [
          IconButton(
            tooltip: appText.storiesOwnAddAnother,
            onPressed: () => context.push(AppRoutes.createStory),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: state is MineFailure
          ? Padding(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: PageFailure(
                  scrollable: true,
                  title: appText.storiesSectionUnavailableTitle,
                  failure: state.failure,
                  onRetry: () =>
                      context.read<MineBloc>().add(const MineRetried()),
                ),
              ),
            )
          : state is! MineLoaded
          ? PageSkeleton(
              child: ListView(
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (var i = 0; i < 8; i++)
                    _tile(context, MinePlaceholders.story(i)),
                ],
              ),
            )
          : state.stories.isEmpty
          ? Center(
              child: Text(
                appText.storiesSectionEmpty,
                style: Styles.quicksand14.copyWith(
                  color: AppColors.of(context).textMuted,
                ),
              ),
            )
          : ListView(
              children: [
                for (final story in state.stories)
                  _tile(
                    context,
                    story,
                    deleting: state.deleting.contains(story.id),
                    onTap: story.isPublic
                        ? () => context.push(AppRoutes.storyViewerFor(story.id))
                        : null,
                    onDelete: () => _confirmDelete(context, story),
                  ),
              ],
            ),
    ),
  );

  /// One of the member's stories: what the loaded list and the skeleton both
  /// draw.
  Widget _tile(
    BuildContext context,
    Story story, {
    bool deleting = false,
    VoidCallback? onTap,
    VoidCallback? onDelete,
  }) => ListTile(
    title: Text(
      story.caption ?? appText.storiesTileYours,
      style: Styles.quicksand14Bold,
    ),
    subtitle: Text(
      storyStatusLabel(appText, story),
      style: Styles.quicksand12.copyWith(
        color: AppColors.of(context).textMuted,
      ),
    ),
    onTap: onTap,
    trailing: IconButton(
      icon: deleting
          ? const BusySpinner(size: 20, color: Palette.violet)
          : const Icon(Icons.delete_outline),
      tooltip: appText.storiesDeleteConfirm,
      onPressed: deleting ? null : onDelete,
    ),
  );

  Future<void> _confirmDelete(BuildContext context, Story story) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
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
    if (confirmed == true && context.mounted) {
      context.read<MineBloc>().add(MineDeleteRequested(story));
    }
  }
}
