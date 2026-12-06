import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/empty_state.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../domain/entities/explore.dart';
import '../../../domain/entities/profile_incomplete.dart';
import '../../../presentation/widgets/complete_profile_note.dart';
import '../../../presentation/widgets/load_more_footer.dart';
import '../../../presentation/widgets/discovery_skeletons.dart';
import '../../../presentation/widgets/member_actions.dart';
import '../bloc/explore_bloc.dart';
import '../bloc/explore_event.dart';
import '../bloc/explore_state.dart';
import '../widgets/explore_tile.dart';

/// Explore: search profiles, filter by city and interest, and switch to the
/// members who are online now.
class ExplorePage extends StatefulWidget {
  const ExplorePage({super.key});

  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  static const _searchDelay = Duration(milliseconds: 400);

  final _search = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  ExploreBloc get _bloc => context.read<ExploreBloc>();

  void _filters(ExploreFilters Function(ExploreFilters) change) =>
      _bloc.add(ExploreFiltersChanged(change(_bloc.state.filters)));

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(_searchDelay, () {
      if (mounted) _filters((f) => _with(f, query: value));
    });
  }

  static ExploreFilters _with(
    ExploreFilters f, {
    String? query,
    String? city,
    String? interest,
  }) => ExploreFilters(
    query: query ?? f.query,
    city: city ?? f.city,
    interest: interest ?? f.interest,
    ageRange: f.ageRange,
    actions: f.actions,
  );

  Future<void> _refresh() {
    final done = Completer<void>();
    _bloc.add(ExploreRefreshRequested(done: done));
    return done.future;
  }

  /// "All" is the filter's "no filter" value, never sent to the API.
  List<String> _options(List<String> available, String selected) => [
    ExploreFilters.none,
    ...available,
    if (selected != ExploreFilters.none && !available.contains(selected))
      selected,
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return BlocConsumer<ExploreBloc, ExploreState>(
      listenWhen: (previous, current) => current is ExploreActionFailed,
      listener: (context, state) {
        if (state is ExploreActionFailed) {
          AppToast.error(context, l10n.failureMessage(state.failure));
        }
      },
      builder: (context, state) {
        final loaded = state is ExploreLoaded ? state : null;
        final cities = _options(loaded?.cities ?? const [], state.filters.city);
        final interests = _options(
          loaded?.interests ?? const [],
          state.filters.interest,
        );
        final onlineOnly = state.scope == ExploreScope.online;
        return PageScroll(
          onRefresh: _refresh,
          children: [
            PageHeading(
              eyebrow: l10n.discoveryExploreEyebrow,
              title: l10n.commonNavExplorePeople,
              subtitle: l10n.discoveryExploreSubtitle,
            ),
            TextField(
              controller: _search,
              onChanged: _onSearch,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: l10n.discoveryExploreSearchHint,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _FilterDropdown(
                    label: l10n.discoveryExploreCity,
                    value: state.filters.city,
                    options: cities,
                    allLabel: l10n.discoveryExploreFilterAll,
                    onChanged: (v) => _filters((f) => _with(f, city: v)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _FilterDropdown(
                    label: l10n.discoveryExploreInterest,
                    value: state.filters.interest,
                    options: interests,
                    allLabel: l10n.discoveryExploreFilterAll,
                    onChanged: (v) => _filters((f) => _with(f, interest: v)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilterChip(
                avatar: const Icon(Icons.bolt, size: 16),
                label: Text(l10n.discoveryExploreOnlineNow),
                tooltip: l10n.discoveryExploreOnlineTooltip,
                selected: onlineOnly,
                materialTapTargetSize: MaterialTapTargetSize.padded,
                onSelected: (value) => _bloc.add(
                  ExploreScopeChanged(
                    value ? ExploreScope.online : ExploreScope.all,
                  ),
                ),
              ),
            ),
            if (loaded?.refreshing ?? false)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: LinearProgressIndicator(minHeight: 2),
              ),
            const SizedBox(height: 7),
            ..._body(context, state, onlineOnly),
          ],
        );
      },
    );
  }

  List<Widget> _body(
    BuildContext context,
    ExploreState state,
    bool onlineOnly,
  ) {
    final l10n = appText;
    return switch (state) {
      ExploreInitial() || ExploreLoading() => const [MemberGridSkeleton()],
      ExploreFailure(:final failure) when failure.profileIncomplete => const [
        CompleteProfileNote(),
      ],
      ExploreFailure(:final failure) => [
        ErrorNote(
          title: l10n.discoveryDiscoverProfilesUnavailable,
          message: l10n.failureMessage(failure),
          onRetry: () => _bloc.add(const ExploreRetried()),
        ),
      ],
      ExploreLoaded(:final items) when items.isEmpty => [
        if (onlineOnly && state.filters.query.trim().isEmpty)
          EmptyState(
            icon: Icons.bolt,
            title: l10n.discoveryExploreOnlineEmptyTitle,
            message: l10n.discoveryExploreOnlineEmptyMessage,
          )
        else
          EmptyState(
            icon: Icons.search_off,
            title: l10n.discoveryExploreEmptyTitle,
            message: l10n.discoveryExploreEmptyMessage,
          ),
      ],
      ExploreLoaded() => [
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth > 580 ? 3 : 2;
            return GridView.builder(
              // PageScroll already pads for the shell's floating button.
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: state.items.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: .72,
              ),
              itemBuilder: (context, i) {
                final member = state.items[i];
                return ExploreTile(
                  key: ValueKey('explore-${member.id}'),
                  member: member,
                  onTap: () => openMemberProfile(
                    context,
                    member,
                    onBlocked: () => _bloc.add(ExploreMemberRemoved(member.id)),
                  ),
                );
              },
            );
          },
        ),
        const SizedBox(height: 12),
        LoadMoreFooter(
          shown: state.items.length,
          total: state.total,
          hasMore: state.hasMore,
          loadingMore: state.loadingMore,
          failure: state.loadMoreFailure,
          onLoadMore: () => _bloc.add(const ExploreLoadMoreRequested()),
        ),
        const SizedBox(height: 15),
        Text(
          state.viewerIsGirl
              ? l10n.discoveryExploreTotalBoys(state.total)
              : l10n.discoveryExploreTotalProfiles(state.total),
          style: Styles.quicksand12.copyWith(
            color: AppColors.of(context).textMuted,
          ),
        ),
      ],
    };
  }
}

class _FilterDropdown extends StatelessWidget {
  const _FilterDropdown({
    required this.label,
    required this.value,
    required this.options,
    required this.allLabel,
    required this.onChanged,
  });

  final String label;
  final String value;
  final List<String> options;
  final String allLabel;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
    value: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    dropdownColor: AppColors.of(context).surfaceRaised,
    iconEnabledColor: Palette.violet,
    items: [
      for (final option in options)
        DropdownMenuItem(
          value: option,
          child: Text(
            option == ExploreFilters.none ? allLabel : option,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
    ],
    onChanged: (v) => onChanged(v ?? ExploreFilters.none),
  );
}
