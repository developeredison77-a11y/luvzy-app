import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../presentation/story_labels.dart';
import '../bloc/mine_bloc.dart';
import '../bloc/mine_event.dart';
import '../bloc/mine_state.dart';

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
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(appText.failureMessage(state.failure)),
                  TextButton(
                    onPressed: () =>
                        context.read<MineBloc>().add(const MineRetried()),
                    child: Text(appText.commonActionRetry),
                  ),
                ],
              ),
            )
          : state is! MineLoaded
          ? const Center(child: CircularProgressIndicator())
          : state.stories.isEmpty
          ? Center(child: Text(appText.storiesSectionEmpty))
          : ListView(
              children: [
                for (final story in state.stories)
                  ListTile(
                    title: Text(story.caption ?? appText.storiesTileYours),
                    subtitle: Text(storyStatusLabel(appText, story)),
                    onTap: story.isPublic
                        ? () => context.push(AppRoutes.storyViewerFor(story.id))
                        : null,
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: appText.storiesDeleteConfirm,
                      onPressed: state.deleting.contains(story.id)
                          ? null
                          : () async {
                              final confirmed = await showDialog<bool>(
                                context: context,
                                builder: (context) => AlertDialog(
                                  title: Text(appText.storiesDeleteTitle),
                                  content: Text(appText.storiesDeleteMessage),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(context, false),
                                      child: Text(appText.commonActionCancel),
                                    ),
                                    FilledButton(
                                      onPressed: () =>
                                          Navigator.pop(context, true),
                                      child: Text(appText.storiesDeleteConfirm),
                                    ),
                                  ],
                                ),
                              );
                              if (confirmed == true && context.mounted) {
                                context.read<MineBloc>().add(
                                  MineDeleteRequested(story),
                                );
                              }
                            },
                    ),
                  ),
              ],
            ),
    ),
  );
}
