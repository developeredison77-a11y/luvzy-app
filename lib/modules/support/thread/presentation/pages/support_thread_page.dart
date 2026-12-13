import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/busy_spinner.dart';
import '../../../../../shared/widgets/empty_state.dart';
import '../../../../../shared/widgets/page_failure.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/skeletons.dart';
import '../../../domain/entities/support_rules.dart';
import '../../../requests/presentation/widgets/support_labels.dart';
import '../bloc/support_thread_bloc.dart';
import '../bloc/support_thread_event.dart';
import '../bloc/support_thread_state.dart';
import '../widgets/support_message_bubble.dart';

/// One contact request's chat with the LUVZY team (`/contact-us/SR-…`).
/// Website: `ContactUsPage.tsx`.
class SupportThreadPage extends StatefulWidget {
  const SupportThreadPage({super.key});

  @override
  State<SupportThreadPage> createState() => _SupportThreadPageState();
}

class _SupportThreadPageState extends State<SupportThreadPage> {
  final _reply = TextEditingController();
  final _scroll = ScrollController();
  late final AppLifecycleListener _lifecycle;
  int _shownMessages = 0;

  /// The server's message about the reply text, shown under the field until
  /// the member edits it or sends again.
  String? _bodyError;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => _setActive(true),
      onInactive: () => _setActive(false),
      onHide: () => _setActive(false),
    );
  }

  void _setActive(bool active) {
    if (!mounted) return;
    context.read<SupportThreadBloc>().add(SupportThreadActivityChanged(active));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _reply.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  void _send() {
    final text = _reply.text;
    if (text.trim().isEmpty) {
      AppToast.info(context, appText.supportReplyEmpty);
      return;
    }
    if (_bodyError != null) setState(() => _bodyError = null);
    context.read<SupportThreadBloc>().add(SupportThreadMessageSubmitted(text));
  }

  void _replyEdited() {
    if (_bodyError != null) setState(() => _bodyError = null);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: l10n.commonActionBack,
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.supportRequests),
        ),
        title: Text(l10n.supportThreadTitle),
      ),
      body: SafeArea(
        top: false,
        child: BlocConsumer<SupportThreadBloc, SupportThreadState>(
          listener: (context, state) {
            switch (state) {
              case SupportThreadMessageSent():
                _reply.clear();
                AppToast.success(context, l10n.supportThreadToastSent);
              case SupportThreadSendFailed(:final failure):
                final bodyError = failure.fieldError('body');
                if (bodyError != null) {
                  setState(() => _bodyError = bodyError);
                } else {
                  AppToast.error(context, supportReplyError(l10n, failure));
                }
              default:
                break;
            }
            if (state is SupportThreadLoaded &&
                state.thread.messages.length != _shownMessages) {
              _shownMessages = state.thread.messages.length;
              _scrollToEnd();
            }
          },
          builder: (context, state) => switch (state) {
            SupportThreadInitial() || SupportThreadLoading() => const Padding(
              padding: EdgeInsets.all(20),
              child: _ThreadSkeleton(),
            ),
            SupportThreadNotFound() => Padding(
              padding: const EdgeInsets.all(20),
              child: EmptyState(
                icon: Icons.search_off_rounded,
                title: l10n.supportThreadNotFound,
                message: l10n.supportThreadNotFoundMessage,
                action: AppOutlineButton(
                  label: l10n.supportBackToRequests,
                  onPressed: () => context.go(AppRoutes.supportRequests),
                ),
              ),
            ),
            SupportThreadFailure(:final failure) => Padding(
              padding: const EdgeInsets.all(20),
              child: PageFailure(
                scrollable: true,
                title: l10n.supportThreadUnavailable,
                failure: failure,
                onRetry: () => context.read<SupportThreadBloc>().add(
                  const SupportThreadRetried(),
                ),
              ),
            ),
            SupportThreadLoaded() => _thread(context, state),
          },
        ),
      ),
    );
  }

  Widget _thread(BuildContext context, SupportThreadLoaded state) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final thread = state.thread;
    final topic = thread.topic;
    final (status, color) = supportStatusLabel(
      l10n,
      resolved: thread.isResolved,
    );
    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            color: Palette.violet,
            onRefresh: () {
              final done = Completer<void>();
              context.read<SupportThreadBloc>().add(
                SupportThreadRefreshRequested(done: done),
              );
              return done.future;
            },
            child: ListView(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              children: [
                Semantics(
                  header: true,
                  child: Text(thread.subject, style: Styles.quicksand18Bold),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SupportStatusPill(label: status, color: color),
                    if (topic != null)
                      Text(
                        supportTopicLabel(l10n, topic),
                        style: Styles.quicksand12.copyWith(
                          color: colors.textDim,
                        ),
                      ),
                    Text(
                      thread.reference,
                      style: Styles.quicksand12.copyWith(color: colors.textDim),
                    ),
                  ],
                ),
                if (thread.isResolved) ...[
                  const SizedBox(height: 8),
                  Text(
                    l10n.supportThreadResolvedNote,
                    style: Styles.quicksand12.copyWith(color: colors.textMuted),
                  ),
                ],
                const SizedBox(height: 14),
                for (final message in thread.messages)
                  SupportMessageBubble(
                    key: ValueKey(message.id),
                    message: message,
                  ),
              ],
            ),
          ),
        ),
        _Composer(
          controller: _reply,
          sending: state.sending,
          errorText: _bodyError,
          onChanged: _replyEdited,
          onSend: _send,
        ),
      ],
    );
  }
}

/// Text for a failed reply: the rate limit (10 a minute) in the app's own
/// words, then the server's `body` message, then its general message.
String supportReplyError(AppText l10n, Failure failure) {
  if (failure.kind == FailureKind.rateLimited) return l10n.errorsRateLimited;
  return failure.fieldError('body') ?? l10n.failureMessage(failure);
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.sending,
    required this.errorText,
    required this.onChanged,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool sending;
  final String? errorText;
  final VoidCallback onChanged;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: Glass.barFill,
        border: const Border(top: BorderSide(color: Glass.hairline)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              enabled: !sending,
              minLines: 1,
              maxLines: 5,
              maxLength: SupportRules.messageMax,
              textInputAction: TextInputAction.newline,
              onChanged: (_) => onChanged(),
              decoration: InputDecoration(
                hintText: l10n.supportReplyHint,
                counterText: '',
                errorText: errorText,
              ),
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            tooltip: l10n.supportReplySend,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: sending ? null : onSend,
            icon: sending
                ? const BusySpinner(
                    size: 20,
                    strokeWidth: 2,
                    color: Palette.violet,
                  )
                : const Icon(Icons.send_rounded, color: Palette.violet),
          ),
        ],
      ),
    );
  }
}

/// Chat-bubble placeholders: alternating support and member messages.
class _ThreadSkeleton extends StatelessWidget {
  const _ThreadSkeleton();

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    label: appText.commonLoading,
    child: const ExcludeSemantics(
      child: SkeletonShimmer(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: LoadingSkeleton(height: 64, width: 240, radius: 18),
            ),
            SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: LoadingSkeleton(height: 48, width: 200, radius: 18),
            ),
            SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: LoadingSkeleton(height: 80, width: 260, radius: 18),
            ),
          ],
        ),
      ),
    ),
  );
}
