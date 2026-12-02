import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../domain/entities/story_comment.dart';
import '../../../presentation/story_labels.dart';
import '../bloc/comments_bloc.dart';
import '../bloc/comments_event.dart';
import '../bloc/comments_state.dart';

class StoryCommentsPage extends StatefulWidget {
  const StoryCommentsPage({super.key});
  @override
  State<StoryCommentsPage> createState() => _StoryCommentsPageState();
}

class _StoryCommentsPageState extends State<StoryCommentsPage> {
  final controller = TextEditingController();
  StoryComment? replyTo;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocConsumer<CommentsBloc, CommentsState>(
    listener: (context, state) {
      if (state is CommentPosted) {
        controller.clear();
        setState(() => replyTo = null);
      } else if (state is CommentsActionFailed) {
        AppToast.error(context, appText.failureMessage(state.failure));
      }
    },
    builder: (context, state) => Scaffold(
      appBar: AppBar(title: Text(appText.storiesCommentsTitle)),
      body: state is CommentsFailure
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(appText.failureMessage(state.failure)),
                  TextButton(
                    onPressed: () => context.read<CommentsBloc>().add(
                      const CommentsRetried(),
                    ),
                    child: Text(appText.commonActionRetry),
                  ),
                ],
              ),
            )
          : state is! CommentsLoaded
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: state.items.isEmpty
                      ? Center(
                          child: Text(
                            appText.storiesCommentsEmpty,
                            textAlign: TextAlign.center,
                          ),
                        )
                      : ListView(
                          children: [
                            for (final comment in state.items) ...[
                              _tile(context, comment),
                              if (comment.replyCount > 0 &&
                                  !state.replies.containsKey(comment.id))
                                TextButton(
                                  onPressed: () => context
                                      .read<CommentsBloc>()
                                      .add(CommentRepliesRequested(comment.id)),
                                  child: Text(
                                    appText.storiesCommentsViewReplies(
                                      comment.replyCount,
                                    ),
                                  ),
                                ),
                              for (final reply
                                  in state.replies[comment.id] ??
                                      const <StoryComment>[])
                                _tile(context, reply, reply: true),
                            ],
                            if (state.hasMore)
                              TextButton(
                                onPressed: state.loadingMore
                                    ? null
                                    : () => context.read<CommentsBloc>().add(
                                        const CommentsLoadMoreRequested(),
                                      ),
                                child: Text(appText.storiesCommentsLoadMore),
                              ),
                          ],
                        ),
                ),
                if (replyTo != null)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          appText.storiesCommentsReplyingTo(
                            replyTo!.authorName,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: appText.storiesCommentsCancelReply,
                        onPressed: () => setState(() => replyTo = null),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    18,
                    0,
                    18,
                    20 + MediaQuery.viewInsetsOf(context).bottom,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: controller,
                          maxLength: 240,
                          decoration: InputDecoration(
                            counterText: '',
                            hintText: replyTo == null
                                ? appText.storiesCommentsHint
                                : appText.storiesCommentsReplyHint,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: appText.storiesCommentsSend,
                        onPressed: state.posting
                            ? null
                            : () => context.read<CommentsBloc>().add(
                                CommentPostRequested(
                                  controller.text,
                                  parentId: replyTo?.id,
                                ),
                              ),
                        icon: const Icon(
                          Icons.send_rounded,
                          color: Palette.violet,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    ),
  );

  Widget _tile(
    BuildContext context,
    StoryComment comment, {
    bool reply = false,
  }) => ListTile(
    contentPadding: EdgeInsetsDirectional.only(start: reply ? 36 : 0),
    leading: CircleAvatar(
      radius: 16,
      child: Text(
        comment.authorName.isEmpty ? 'L' : comment.authorName[0].toUpperCase(),
      ),
    ),
    title: Text(comment.body, style: const TextStyle(fontSize: 13)),
    subtitle: Text(
      '${comment.authorName} · ${commentAgo(appText, comment.createdAt)}',
      style: const TextStyle(fontSize: 10, color: Palette.dim),
    ),
    trailing: Wrap(
      children: [
        if (!reply)
          IconButton(
            tooltip: appText.storiesCommentsReply,
            onPressed: () => setState(() => replyTo = comment),
            icon: const Icon(Icons.reply, size: 18),
          ),
        if (comment.canDelete)
          IconButton(
            tooltip: appText.storiesCommentsDelete,
            onPressed: () => context.read<CommentsBloc>().add(
              CommentDeleteRequested(comment),
            ),
            icon: const Icon(Icons.delete_outline, size: 18),
          ),
      ],
    ),
  );
}
