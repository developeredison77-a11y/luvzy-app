import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/page_failure.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../../../shared/widgets/pagination/load_more_trigger.dart';
import '../../../../../shared/widgets/pagination/pagination_footer.dart';
import '../../../../calls/calls/presentation/widgets/call_peer_safety.dart'
    show CallReportSheet;
import '../../../../safety/domain/entities/member_report.dart';
import '../../../../safety/report/presentation/widgets/report_member_sheet.dart';
import '../../../../safety/safety_module.dart';
import '../../../domain/entities/story_comment.dart';
import '../../../presentation/story_labels.dart';
import '../../../presentation/story_profile_tap.dart';
import '../bloc/comments_bloc.dart';
import '../bloc/comments_event.dart';
import '../bloc/comments_state.dart';
import '../widgets/comments_placeholders.dart';

class StoryCommentsPage extends StatefulWidget {
  const StoryCommentsPage({this.reportSheet = SafetySheets.report, super.key});

  /// The safety module's report sheet (tests pass a fake).
  final CallReportSheet reportSheet;

  @override
  State<StoryCommentsPage> createState() => _StoryCommentsPageState();
}

class _StoryCommentsPageState extends State<StoryCommentsPage> {
  final controller = TextEditingController();
  final scroll = ScrollController();
  StoryComment? replyTo;

  /// The server's message about the comment text, shown under the field
  /// until the member edits it or posts again.
  String? _bodyError;

  void _clearBodyError() {
    if (_bodyError != null) setState(() => _bodyError = null);
  }

  @override
  void dispose() {
    scroll.dispose();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _KeyboardInset(
    child: BlocConsumer<CommentsBloc, CommentsState>(
      listener: (context, state) {
        if (state is CommentPosted) {
          AppToast.success(
            context,
            replyTo == null
                ? appText.storiesCommentsToastPosted
                : appText.storiesCommentsToastReplyPosted,
          );
          final reply = replyTo != null;
          controller.clear();
          setState(() => replyTo = null);
          // As in Facebook: the keyboard closes and the new comment shows.
          // A comment is added at the top of the list, so scroll there; a
          // reply stays under its comment where the member already is.
          FocusManager.instance.primaryFocus?.unfocus();
          if (!reply) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && scroll.hasClients) {
                scroll.animateTo(
                  0,
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOut,
                );
              }
            });
          }
        } else if (state is CommentDeleted) {
          AppToast.success(context, appText.storiesCommentsToastDeleted);
        } else if (state is CommentsActionFailed) {
          final bodyError = state.action == CommentsAction.post
              ? state.failure.fieldError('body')
              : null;
          if (bodyError != null) {
            setState(() => _bodyError = bodyError);
          } else {
            AppToast.error(context, appText.failureMessage(state.failure));
          }
        }
      },
      builder: (context, state) => Scaffold(
        // The composer pads itself by the keyboard height (_ComposerInset);
        // letting the Scaffold shrink the body as well counted the keyboard
        // twice and overflowed the page.
        resizeToAvoidBottomInset: false,
        appBar: AppBar(title: Text(appText.storiesCommentsTitle)),
        body: state is CommentsFailure
            ? Padding(
                padding: const EdgeInsets.all(20),
                child: Center(
                  child: PageFailure(
                    scrollable: true,
                    title: appText.storiesSectionUnavailableTitle,
                    failure: state.failure,
                    onRetry: () => context.read<CommentsBloc>().add(
                      const CommentsRetried(),
                    ),
                  ),
                ),
              )
            : state is! CommentsLoaded
            ? Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      physics: const NeverScrollableScrollPhysics(),
                      child: _skeleton(8),
                    ),
                  ),
                  _composer(context),
                ],
              )
            : Column(
                children: [
                  Expanded(
                    child: state.items.isEmpty
                        ? Center(
                            child: Text(
                              appText.storiesCommentsEmpty,
                              textAlign: TextAlign.center,
                              style: Styles.quicksand14.copyWith(
                                color: AppColors.of(context).textMuted,
                              ),
                            ),
                          )
                        : LoadMoreTrigger(
                            controller: scroll,
                            enabled:
                                state.hasMore &&
                                !state.loadingMore &&
                                state.loadMoreFailure == null,
                            itemCount: state.items.length,
                            onLoadMore: () => context.read<CommentsBloc>().add(
                              const CommentsLoadMoreRequested(),
                            ),
                            child: _list(context, state),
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
                  _composer(
                    context,
                    onSend: state.posting
                        ? null
                        : () {
                            _clearBodyError();
                            context.read<CommentsBloc>().add(
                              CommentPostRequested(
                                controller.text,
                                parentId: replyTo?.id,
                              ),
                            );
                          },
                  ),
                ],
              ),
      ),
    ),
  );

  /// The comment field and send button; [onSend] null while it cannot send.
  Widget _composer(BuildContext context, {VoidCallback? onSend}) =>
      _ComposerInset(
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                maxLength: 240,
                onChanged: (_) => _clearBodyError(),
                decoration: InputDecoration(
                  counterText: '',
                  errorText: _bodyError,
                  hintText: replyTo == null
                      ? appText.storiesCommentsHint
                      : appText.storiesCommentsReplyHint,
                ),
              ),
            ),
            IconButton(
              tooltip: appText.storiesCommentsSend,
              onPressed: onSend,
              icon: const Icon(Icons.send_rounded, color: Palette.violet),
            ),
          ],
        ),
      );

  /// [count] real rows of placeholder comments, painted as bones: a full
  /// first load, a few under the list, or one reply.
  Widget _skeleton(int count, {bool reply = false}) => PageSkeleton(
    child: Column(
      children: [
        for (var i = 0; i < count; i++)
          _tile(context, CommentsPlaceholders.comment(i), reply: reply),
      ],
    ),
  );

  /// Comments, their replies, reply footers and the page footer as one lazy
  /// list.
  Widget _list(BuildContext context, CommentsLoaded state) {
    final rows = <_Row>[];
    for (final comment in state.items) {
      rows.add(_Row(comment: comment));
      final thread = state.replies[comment.id];
      if (thread == null) {
        if (comment.replyCount > 0) {
          rows.add(_Row(comment: comment, viewReplies: true));
        }
        continue;
      }
      for (final reply in thread.items) {
        rows.add(_Row(comment: reply, reply: true));
      }
      if (thread.hasMore || thread.loadingMore || thread.failure != null) {
        rows.add(_Row(comment: comment, thread: thread));
      }
    }
    rows.add(const _Row.footer());
    return ListView.builder(
      controller: scroll,
      itemCount: rows.length,
      itemBuilder: (context, index) {
        final row = rows[index];
        final comment = row.comment;
        if (comment == null) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: PaginationFooter(
              hasMore: state.hasMore,
              loading: state.loadingMore,
              failure: state.loadMoreFailure,
              onRetry: () => context.read<CommentsBloc>().add(
                const CommentsLoadMoreRequested(retry: true),
              ),
              skeleton: _skeleton(2),
            ),
          );
        }
        final thread = row.thread;
        if (thread != null) {
          return _ReplyFooter(
            key: ValueKey('replies-footer-${comment.id}'),
            commentId: comment.id,
            thread: thread,
            skeleton: _skeleton(1, reply: true),
          );
        }
        if (row.viewReplies) {
          return TextButton(
            onPressed: () => context.read<CommentsBloc>().add(
              CommentRepliesRequested(comment.id),
            ),
            child: Text(appText.storiesCommentsViewReplies(comment.replyCount)),
          );
        }
        return _tile(context, comment, reply: row.reply);
      },
    );
  }

  /// Opens the author's profile on top of the comments; nothing for the
  /// signed-in member's own comment (or a skeleton row).
  VoidCallback? _openAuthor(BuildContext context, StoryComment comment) =>
      comment.canDelete || comment.authorId <= 0
      ? null
      : () => context.push(AppRoutes.memberProfileFullFor(comment.authorId));

  /// Reports the author of someone else's [comment]; after a block the
  /// comments are read again.
  Future<void> _report(StoryComment comment) async {
    final bloc = context.read<CommentsBloc>();
    final outcome = await widget.reportSheet(
      context,
      ReportTarget(
        userId: comment.authorId,
        name: comment.authorName,
        source: ReportSource.storyComment,
        storyCommentId: comment.id,
      ),
    );
    if (mounted && (outcome?.blocked ?? false)) {
      bloc.add(const CommentsRetried());
    }
  }

  Widget _tile(
    BuildContext context,
    StoryComment comment, {
    bool reply = false,
  }) {
    final open = _openAuthor(context, comment);
    return ListTile(
      contentPadding: EdgeInsetsDirectional.only(start: reply ? 36 : 0),
      leading: StoryProfileTap(
        name: comment.authorName,
        onTap: open,
        excludeFromSemantics: true,
        child: MemberAvatar(
          name: comment.authorName,
          photoUrl: comment.authorPhotoUrl,
          size: 32,
        ),
      ),
      title: Text(comment.body, style: Styles.quicksand13),
      subtitle: StoryProfileTap(
        name: comment.authorName,
        onTap: open,
        detail: commentAgo(appText, comment.createdAt),
        child: Text(
          '${comment.authorName} · ${commentAgo(appText, comment.createdAt)}',
          style: Styles.quicksand10.copyWith(
            color: AppColors.of(context).textDim,
          ),
        ),
      ),
      trailing: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (!reply)
            TextButton(
              onPressed: () => setState(() => replyTo = comment),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                minimumSize: const Size(0, 36),
              ),
              child: Text(
                appText.storiesCommentsReply,
                style: Styles.quicksand12.copyWith(
                  color: AppColors.of(context).textMuted,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          if (!comment.canDelete && comment.authorId > 0)
            IconButton(
              tooltip: appText.safetyMenuReport,
              onPressed: () => _report(comment),
              icon: const Icon(Icons.flag_outlined, size: 18),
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
}

/// Publishes the keyboard height measured above the Scaffold. Only
/// [_ComposerInset] depends on it, so a keyboard animation rebuilds that
/// padding and not the comment list. [child] is built once by the page, so
/// this wrapper's per-frame rebuild reuses the same subtree.
class _KeyboardInset extends StatelessWidget {
  const _KeyboardInset({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => _KeyboardInsetData(
    bottom: MediaQuery.viewInsetsOf(context).bottom,
    child: child,
  );
}

class _KeyboardInsetData extends InheritedWidget {
  const _KeyboardInsetData({required this.bottom, required super.child});

  final double bottom;

  @override
  bool updateShouldNotify(_KeyboardInsetData old) => bottom != old.bottom;
}

/// Comment field padding, including the keyboard height.
class _ComposerInset extends StatelessWidget {
  const _ComposerInset({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bottom = context
        .dependOnInheritedWidgetOfExactType<_KeyboardInsetData>()!
        .bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(18, 0, 18, 20 + bottom),
      child: child,
    );
  }
}

/// One row of the flattened comment list.
class _Row {
  const _Row({
    required this.comment,
    this.reply = false,
    this.viewReplies = false,
    this.thread,
  });

  /// The page footer row.
  const _Row.footer()
    : comment = null,
      reply = false,
      viewReplies = false,
      thread = null;

  final StoryComment? comment;
  final bool reply;
  final bool viewReplies;

  /// Set on the row that ends a reply thread with more to load.
  final ReplyThread? thread;
}

/// End of a reply thread. It exists only while the thread has more pages, so
/// building it (the list builds rows just before they scroll into view)
/// asks for the next page of replies; the bloc ignores repeated asks.
class _ReplyFooter extends StatefulWidget {
  const _ReplyFooter({
    required this.commentId,
    required this.thread,
    required this.skeleton,
    super.key,
  });

  final int commentId;
  final ReplyThread thread;

  /// The rows shown while the next replies load.
  final Widget skeleton;

  @override
  State<_ReplyFooter> createState() => _ReplyFooterState();
}

class _ReplyFooterState extends State<_ReplyFooter> {
  @override
  void initState() {
    super.initState();
    _ask();
  }

  @override
  void didUpdateWidget(_ReplyFooter old) {
    super.didUpdateWidget(old);
    if (old.thread.items.length != widget.thread.items.length ||
        (old.thread.failure != null && widget.thread.failure == null)) {
      _ask();
    }
  }

  void _ask() {
    final thread = widget.thread;
    if (!thread.hasMore || thread.loadingMore || thread.failure != null) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<CommentsBloc>().add(
          CommentRepliesMoreRequested(widget.commentId),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(52, 0, 16, 0),
    child: PaginationFooter(
      hasMore: widget.thread.hasMore,
      loading: widget.thread.loadingMore,
      failure: widget.thread.failure,
      onRetry: () => context.read<CommentsBloc>().add(
        CommentRepliesMoreRequested(widget.commentId, retry: true),
      ),
      skeleton: widget.skeleton,
    ),
  );
}
