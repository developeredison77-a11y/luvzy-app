import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../domain/entities/story_media_check.dart';
import '../../../domain/entities/story_media_file.dart';
import '../bloc/create_story_bloc.dart';
import '../bloc/create_story_event.dart';
import '../bloc/create_story_state.dart';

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
            CreateStoryFailure(:final failure) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(appText.failureMessage(failure)),
                  TextButton(
                    onPressed: () => context.read<CreateStoryBloc>().add(
                      const CreateStoryRetried(),
                    ),
                    child: Text(appText.commonActionRetry),
                  ),
                ],
              ),
            ),
            CreateStoryUnavailable() => Center(
              child: Text(appText.storiesAddUnavailable),
            ),
            CreateStoryForm() => ListView(
              padding: const EdgeInsets.all(20),
              children: [
                ListTile(
                  leading: const Icon(Icons.image_outlined),
                  title: Text(appText.storiesAddChoosePhoto),
                  onTap: state.phase == CreateStoryPhase.idle
                      ? () => context.read<CreateStoryBloc>().add(
                          const StoryMediaPickRequested(StoryMediaKind.photo),
                        )
                      : null,
                ),
                ListTile(
                  leading: const Icon(Icons.video_library_outlined),
                  title: Text(appText.storiesAddChooseVideo),
                  onTap: state.phase == CreateStoryPhase.idle
                      ? () => context.read<CreateStoryBloc>().add(
                          const StoryMediaPickRequested(StoryMediaKind.video),
                        )
                      : null,
                ),
                if (state.media != null)
                  ListTile(
                    title: Text(state.media!.filename),
                    trailing: IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: state.phase == CreateStoryPhase.idle
                          ? () => context.read<CreateStoryBloc>().add(
                              const StoryMediaCleared(),
                            )
                          : null,
                    ),
                  ),
                if (state.issue != null) Text(_issue(state.issue!)),
                TextField(
                  controller: caption,
                  maxLength: storyCaptionLimit,
                  decoration: InputDecoration(
                    hintText: appText.storiesAddCaptionHint,
                  ),
                ),
                FilledButton(
                  onPressed: state.canSubmit
                      ? () => context.read<CreateStoryBloc>().add(
                          StorySubmitted(caption.text),
                        )
                      : null,
                  child: state.phase == CreateStoryPhase.uploading
                      ? const CircularProgressIndicator()
                      : Text(appText.storiesAddShare),
                ),
              ],
            ),
            _ => const Center(child: CircularProgressIndicator()),
          },
        ),
      );

  String _issue(StoryMediaIssue issue) => switch (issue.problem) {
    StoryMediaProblem.imageTooLarge => appText.storiesAddPhotoTooLarge,
    StoryMediaProblem.videoTooLarge => appText.storiesAddVideoTooLarge,
    _ => appText.errorsValidation,
  };
}
