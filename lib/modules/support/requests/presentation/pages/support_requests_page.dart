import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/widgets/empty_state.dart';
import '../../../../../shared/widgets/page_failure.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/luvzy_tabs.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/luvzy_tabs_skeleton.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../bloc/support_requests_bloc.dart';
import '../bloc/support_requests_event.dart';
import '../bloc/support_requests_state.dart';
import '../widgets/support_placeholders.dart';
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
        return [
          PageSkeleton(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _list(
                context,
                SupportRequestsLoaded(SupportPlaceholders.requests(4)),
                skeleton: true,
              ),
            ),
          ),
        ];
      case SupportRequestsFailure(:final failure):
        return [
          PageFailure(
            title: l10n.supportRequestsUnavailable,
            failure: failure,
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
        return _list(context, state);
    }
  }

  /// The filter tabs and the requests; [skeleton] draws them for a
  /// [PageSkeleton] (no live Bloc).
  List<Widget> _list(
    BuildContext context,
    SupportRequestsLoaded state, {
    bool skeleton = false,
  }) {
    final l10n = appText;
    final bloc = context.read<SupportRequestsBloc>();
    final shown = state.shown;
    return [
      if (skeleton)
        LuvzyTabsSkeleton(
          labels: [
            for (final filter in SupportRequestFilter.values)
              _filterLabel(l10n, filter, state.count(filter)),
          ],
        )
      else
        LuvzyTabs<SupportRequestFilter>(
          expand: false,
          items: [
            for (final filter in SupportRequestFilter.values)
              LuvzyTab(
                value: filter,
                label: _filterLabel(l10n, filter, state.count(filter)),
              ),
          ],
          selected: state.filter,
          onSelected: (filter) =>
              bloc.add(SupportRequestsFilterChanged(filter)),
        ),
      const SizedBox(height: 4),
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
            key: skeleton ? null : ValueKey(request.reference),
            request: request,
            onTap: () =>
                _open(context, AppRoutes.supportThreadFor(request.reference)),
          ),
        ),
    ];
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
