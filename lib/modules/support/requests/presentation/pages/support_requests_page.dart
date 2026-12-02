import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/widgets/empty_state.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/skeletons.dart';
import '../bloc/support_requests_bloc.dart';
import '../bloc/support_requests_event.dart';
import '../bloc/support_requests_state.dart';
import '../widgets/support_request_tile.dart';

/// The member's contact requests with the LUVZY team. Website:
/// `ContactUsPage.tsx` (`/contact-us`). Open to members waiting for
/// verification or for Host Terms too.
class SupportRequestsPage extends StatelessWidget {
  const SupportRequestsPage({super.key});

  Future<void> _open(BuildContext context, String location) async {
    final bloc = context.read<SupportRequestsBloc>();
    await context.push(location);
    if (!bloc.isClosed) bloc.add(const SupportRequestsRefreshRequested());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: l10n.commonActionBack,
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.help),
        ),
        title: Text(l10n.supportContactUsTitle),
      ),
      body: SafeArea(
        top: false,
        child: BlocBuilder<SupportRequestsBloc, SupportRequestsState>(
          builder: (context, state) {
            final bloc = context.read<SupportRequestsBloc>();
            return PageScroll(
              onRefresh: () {
                final done = Completer<void>();
                bloc.add(SupportRequestsRefreshRequested(done: done));
                return done.future;
              },
              children: [
                PageHeading(
                  eyebrow: l10n.supportEyebrow,
                  title: l10n.supportContactUsTitle,
                  subtitle: l10n.supportContactUsSubtitle,
                ),
                GradientButton(
                  label: l10n.supportNewRequest,
                  icon: Icons.edit_outlined,
                  onPressed: () => _open(context, AppRoutes.newSupportRequest),
                ),
                const SizedBox(height: 18),
                ..._body(context, state),
                const SizedBox(height: 8),
                AppOutlineButton(
                  label: l10n.commonNavHelpFaq,
                  icon: Icons.menu_book_outlined,
                  onPressed: () => context.canPop()
                      ? context.pop()
                      : context.go(AppRoutes.help),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context, SupportRequestsState state) {
    final l10n = appText;
    final bloc = context.read<SupportRequestsBloc>();
    switch (state) {
      case SupportRequestsInitial() || SupportRequestsLoading():
        return const [SkeletonList(count: 3, itemHeight: 96)];
      case SupportRequestsFailure(:final failure):
        return [
          ErrorNote(
            title: l10n.supportRequestsUnavailable,
            message: l10n.failureMessage(failure),
            onRetry: () => bloc.add(const SupportRequestsRetried()),
          ),
        ];
      case SupportRequestsLoaded():
        if (state.requests.isEmpty) {
          return [
            EmptyState(
              icon: Icons.support_agent_rounded,
              title: l10n.supportRequestsEmptyTitle,
              message: l10n.supportRequestsEmptyMessage,
            ),
          ];
        }
        final shown = state.shown;
        return [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final filter in SupportRequestFilter.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      label: Text(
                        _filterLabel(l10n, filter, state.count(filter)),
                      ),
                      selected: state.filter == filter,
                      onSelected: (_) =>
                          bloc.add(SupportRequestsFilterChanged(filter)),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (shown.isEmpty)
            EmptyState(
              icon: Icons.filter_alt_off_outlined,
              title: l10n.supportRequestsNoneInFilter,
              message: l10n.supportRequestsNoneInFilterMessage,
            ),
          for (final request in shown)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SupportRequestTile(
                key: ValueKey(request.reference),
                request: request,
                onTap: () => _open(
                  context,
                  AppRoutes.supportThreadFor(request.reference),
                ),
              ),
            ),
        ];
    }
  }

  static String _filterLabel(
    AppText l10n,
    SupportRequestFilter filter,
    int count,
  ) => switch (filter) {
    SupportRequestFilter.all => l10n.supportFilterAll(count),
    SupportRequestFilter.open => l10n.supportFilterOpen(count),
    SupportRequestFilter.resolved => l10n.supportFilterResolved(count),
  };
}
