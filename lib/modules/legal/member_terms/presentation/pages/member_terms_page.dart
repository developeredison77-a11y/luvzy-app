import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../bloc/member_terms_bloc.dart';
import '../bloc/member_terms_event.dart';
import '../bloc/member_terms_state.dart';

/// Asks the member to accept the current Terms of Service and Community
/// Guidelines, with both documents one tap away. "Later" leaves it.
class MemberTermsPage extends StatefulWidget {
  const MemberTermsPage({super.key});

  @override
  State<MemberTermsPage> createState() => _MemberTermsPageState();
}

class _MemberTermsPageState extends State<MemberTermsPage> {
  bool _closing = false;

  /// Leaves once there is nothing to ask and this page is in front (a page
  /// over it, such as a call, is never popped).
  void _closeWhenFront() {
    if (_closing) return;
    _closing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _closing = false;
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      if (context.read<MemberTermsBloc>().state is! MemberTermsIdle) return;
      context.canPop() ? context.pop() : context.go(AppRoutes.home);
    });
  }

  void _onState(BuildContext context, MemberTermsState state) {
    final l10n = appText;
    switch (state) {
      case MemberTermsAcceptFailure(:final failure, :final outdated):
        if (outdated) {
          AppToast.info(context, l10n.legalMemberTermsOutdated);
        } else {
          AppToast.error(context, l10n.failureMessage(failure));
        }
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final current = ModalRoute.isCurrentOf(context) ?? true;
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) return;
        final bloc = context.read<MemberTermsBloc>();
        if (bloc.state is MemberTermsOpen) {
          bloc.add(const MemberTermsDismissed());
        }
      },
      child: Scaffold(
        appBar: AppBar(automaticallyImplyLeading: false),
        body: SafeArea(
          top: false,
          child: BlocConsumer<MemberTermsBloc, MemberTermsState>(
            listener: _onState,
            builder: (context, state) {
              if (state is MemberTermsIdle && current) _closeWhenFront();
              final bloc = context.read<MemberTermsBloc>();
              final accepting = state is MemberTermsAccepting;
              return PageScroll(
                children: [
                  PageHeading(
                    eyebrow: l10n.legalMemberTermsEyebrow,
                    title: l10n.legalMemberTermsTitle,
                    subtitle: l10n.legalMemberTermsSubtitle,
                  ),
                  if (state case MemberTermsAcceptFailure(outdated: true)) ...[
                    StateNote(
                      icon: Icons.update_rounded,
                      title: l10n.legalMemberTermsTitle,
                      message: l10n.legalMemberTermsOutdated,
                      color: Palette.gold,
                    ),
                    const SizedBox(height: 12),
                  ],
                  AppOutlineButton(
                    label: l10n.legalMemberTermsReadTerms,
                    icon: Icons.description_outlined,
                    onPressed: () => context.push(AppRoutes.terms),
                  ),
                  const SizedBox(height: 10),
                  AppOutlineButton(
                    label: l10n.legalMemberTermsReadGuidelines,
                    icon: Icons.menu_book_outlined,
                    onPressed: () => context.push(AppRoutes.guidelines),
                  ),
                  const SizedBox(height: 20),
                  GradientButton(
                    label: l10n.legalMemberTermsAccept,
                    busy: accepting,
                    onPressed: state is MemberTermsOpen && !accepting
                        ? () => bloc.add(const MemberTermsAcceptRequested())
                        : null,
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: accepting
                        ? null
                        : () => bloc.add(const MemberTermsDismissed()),
                    child: Text(l10n.legalMemberTermsLater),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
