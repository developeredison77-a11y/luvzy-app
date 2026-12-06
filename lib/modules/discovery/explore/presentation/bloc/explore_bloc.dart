import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../auth/domain/usecases/get_current_account.dart';
import '../../../domain/entities/explore.dart';
import '../../../domain/entities/member_profile.dart';
import '../../../domain/usecases/explore_members.dart';
import '../../../domain/usecases/set_member_interested.dart';
import '../../../domain/usecases/watch_discovery_changes.dart';
import 'explore_event.dart';
import 'explore_state.dart';

/// A member list from `GET /home/explore`: Explore (everyone, or online
/// now), Matches (mutual) and "You liked". One bloc per list; the scope is
/// fixed except on Explore, where "Online now" switches it.
class ExploreBloc extends Bloc<ExploreEvent, ExploreState> {
  ExploreBloc({
    required ExploreScope scope,
    required ExploreMembers exploreMembers,
    required SetMemberInterested setInterested,
    required GetCurrentAccount getCurrentAccount,
    required WatchDiscoveryChanges watchChanges,
  }) : _scope = scope,
       _exploreMembers = exploreMembers,
       _setInterested = setInterested,
       _getCurrentAccount = getCurrentAccount,
       _watchChanges = watchChanges,
       super(ExploreInitial(scope: scope, filters: const ExploreFilters())) {
    on<ExploreStarted>(_onStarted);
    on<ExploreRetried>((event, emit) => _loadFirst(emit, showLoading: true));
    on<ExploreRefreshRequested>(_onRefresh);
    on<ExploreFiltersChanged>(_onFilters);
    on<ExploreScopeChanged>(_onScope);
    on<ExploreLoadMoreRequested>(_onLoadMore);
    on<ExploreInterestWithdrawn>(_onWithdraw);
    on<ExploreMemberRemoved>(_onRemoved);
    on<ExploreInterestToggled>(_onToggle);
  }

  final ExploreMembers _exploreMembers;
  final SetMemberInterested _setInterested;
  final GetCurrentAccount _getCurrentAccount;
  final WatchDiscoveryChanges _watchChanges;

  ExploreScope _scope;
  ExploreFilters _filters = const ExploreFilters();
  List<String> _cities = const [];
  List<String> _interests = const [];
  bool _viewerIsGirl = false;
  bool _started = false;
  StreamSubscription<void>? _changes;

  /// Bumped by every first-page load; older answers are dropped.
  int _generation = 0;

  Future<void> _onStarted(
    ExploreStarted event,
    Emitter<ExploreState> emit,
  ) async {
    if (_started) return;
    _started = true;
    _changes = _watchChanges().listen(
      (_) => add(const ExploreRefreshRequested()),
    );
    try {
      _viewerIsGirl = (await _getCurrentAccount()).isGirl;
    } on Failure {
      // Only the wording of the total depends on it.
    }
    await _loadFirst(emit, showLoading: true);
  }

  Future<void> _onRefresh(
    ExploreRefreshRequested event,
    Emitter<ExploreState> emit,
  ) async {
    try {
      if (_started) {
        await _loadFirst(emit, showLoading: state is! ExploreLoaded);
      }
    } finally {
      final done = event.done;
      if (done != null && !done.isCompleted) done.complete();
    }
  }

  Future<void> _onFilters(
    ExploreFiltersChanged event,
    Emitter<ExploreState> emit,
  ) async {
    if (event.filters == _filters) return;
    _filters = event.filters;
    await _restart(emit);
  }

  Future<void> _onScope(
    ExploreScopeChanged event,
    Emitter<ExploreState> emit,
  ) async {
    if (event.scope == _scope) return;
    _scope = event.scope;
    await _restart(emit);
  }

  /// New filters or scope: keep the list on screen, marked as refreshing.
  Future<void> _restart(Emitter<ExploreState> emit) async {
    final current = state;
    if (current is ExploreLoaded) {
      emit(_loaded(current, refreshing: true));
      await _loadFirst(emit, showLoading: false);
    } else {
      await _loadFirst(emit, showLoading: true);
    }
  }

  ExploreLoaded _loaded(
    ExploreLoaded from, {
    List<MemberProfile>? items,
    int? currentPage,
    int? lastPage,
    int? total,
    bool? refreshing,
    bool? loadingMore,
    Failure? loadMoreFailure,
    Set<int>? pending,
  }) => ExploreLoaded(
    scope: _scope,
    filters: _filters,
    items: items ?? from.items,
    currentPage: currentPage ?? from.currentPage,
    lastPage: lastPage ?? from.lastPage,
    total: total ?? from.total,
    cities: _cities,
    interests: _interests,
    viewerIsGirl: _viewerIsGirl,
    refreshing: refreshing ?? false,
    loadingMore: loadingMore ?? false,
    loadMoreFailure: loadMoreFailure,
    pending: pending ?? from.pending,
  );

  Future<void> _loadFirst(
    Emitter<ExploreState> emit, {
    required bool showLoading,
  }) async {
    final generation = ++_generation;
    if (showLoading) emit(ExploreLoading(scope: _scope, filters: _filters));
    try {
      final page = await _exploreMembers(scope: _scope, filters: _filters);
      if (generation != _generation) return;
      _cities = page.cities;
      _interests = page.interests;
      final current = state;
      emit(
        ExploreLoaded(
          scope: _scope,
          filters: _filters,
          items: page.items,
          currentPage: page.currentPage,
          lastPage: page.lastPage,
          total: page.total,
          cities: _cities,
          interests: _interests,
          viewerIsGirl: _viewerIsGirl,
          pending: current is ExploreLoaded ? current.pending : const {},
        ),
      );
    } on Failure catch (failure) {
      if (generation != _generation) return;
      final current = state;
      if (current is ExploreLoaded && !current.refreshing) {
        // A failed background reload keeps the list on screen.
        emit(_loaded(current, loadMoreFailure: failure));
      } else {
        emit(
          ExploreFailure(failure: failure, scope: _scope, filters: _filters),
        );
      }
    }
  }

  Future<void> _onLoadMore(
    ExploreLoadMoreRequested event,
    Emitter<ExploreState> emit,
  ) async {
    final start = state;
    if (start is! ExploreLoaded ||
        start.loadingMore ||
        start.refreshing ||
        !start.hasMore) {
      return;
    }
    final generation = _generation;
    emit(_loaded(start, loadingMore: true));
    try {
      final page = await _exploreMembers(
        scope: _scope,
        filters: _filters,
        page: start.currentPage + 1,
      );
      final current = state;
      if (generation != _generation || current is! ExploreLoaded) return;
      // A member that joined meanwhile can shift pages; never list one twice.
      final known = {for (final item in current.items) item.id};
      emit(
        _loaded(
          current,
          items: [
            ...current.items,
            ...page.items.where((item) => !known.contains(item.id)),
          ],
          currentPage: page.currentPage,
          lastPage: page.lastPage,
          total: page.total,
        ),
      );
    } on Failure catch (failure) {
      final current = state;
      if (generation != _generation || current is! ExploreLoaded) return;
      emit(_loaded(current, loadMoreFailure: failure));
    }
  }

  Future<void> _onWithdraw(
    ExploreInterestWithdrawn event,
    Emitter<ExploreState> emit,
  ) async {
    final member = event.member;
    final start = state;
    if (start is! ExploreLoaded || start.pending.contains(member.id)) return;
    emit(
      _loaded(
        start,
        loadingMore: start.loadingMore,
        refreshing: start.refreshing,
        loadMoreFailure: start.loadMoreFailure,
        pending: {...start.pending, member.id},
      ),
    );
    try {
      await _setInterested(
        member,
        liked: member.liked ?? true,
        interestSent: member.interestSent ?? false,
        interested: false,
      );
    } on Failure catch (failure) {
      final current = state;
      if (current is! ExploreLoaded) return;
      emit(
        ExploreActionFailed(
          failure: failure,
          scope: _scope,
          filters: _filters,
          items: current.items,
          currentPage: current.currentPage,
          lastPage: current.lastPage,
          total: current.total,
          cities: _cities,
          interests: _interests,
          viewerIsGirl: _viewerIsGirl,
          pending: {
            for (final id in current.pending)
              if (id != member.id) id,
          },
        ),
      );
      return;
    }
    final current = state;
    if (current is! ExploreLoaded) return;
    emit(
      _loaded(
        current,
        items: [
          for (final item in current.items)
            if (item.id != member.id) item,
        ],
        total: current.total > 0 ? current.total - 1 : 0,
        loadingMore: current.loadingMore,
        refreshing: current.refreshing,
        loadMoreFailure: current.loadMoreFailure,
        pending: {
          for (final id in current.pending)
            if (id != member.id) id,
        },
      ),
    );
  }

  Future<void> _onToggle(
    ExploreInterestToggled event,
    Emitter<ExploreState> emit,
  ) async {
    final member = event.member;
    final start = state;
    if (start is! ExploreLoaded || start.pending.contains(member.id)) return;
    final liked = member.liked ?? false;
    final interestSent = member.interestSent ?? false;
    final interested = !(liked || interestSent);
    emit(
      _loaded(
        start,
        loadingMore: start.loadingMore,
        refreshing: start.refreshing,
        loadMoreFailure: start.loadMoreFailure,
        pending: {...start.pending, member.id},
      ),
    );
    try {
      await _setInterested(
        member,
        liked: liked,
        interestSent: interestSent,
        interested: interested,
      );
    } on Failure catch (failure) {
      final current = state;
      if (current is! ExploreLoaded) return;
      emit(
        ExploreActionFailed(
          failure: failure,
          scope: _scope,
          filters: _filters,
          items: current.items,
          currentPage: current.currentPage,
          lastPage: current.lastPage,
          total: current.total,
          cities: _cities,
          interests: _interests,
          viewerIsGirl: _viewerIsGirl,
          pending: {
            for (final id in current.pending)
              if (id != member.id) id,
          },
        ),
      );
      return;
    }
    final current = state;
    if (current is! ExploreLoaded) return;
    emit(
      _loaded(
        current,
        items: [
          for (final item in current.items)
            if (item.id == member.id)
              MemberProfile(
                id: item.id,
                name: item.name,
                age: item.age,
                city: item.city,
                bio: item.bio,
                work: item.work,
                interests: item.interests,
                photoUrl: item.photoUrl,
                role: item.role,
                online: item.online,
                verified: item.verified,
                isPaidHost: item.isPaidHost,
                actions: item.actions,
                videoRate: item.videoRate,
                audioRate: item.audioRate,
                // Withdrawing removes both the like and the interest on the
                // server; showing interest saves the one for the member's role.
                liked: interested ? (item.isGirl ? true : item.liked) : false,
                interestSent: interested
                    ? (item.isGirl ? item.interestSent : true)
                    : false,
              )
            else
              item,
        ],
        loadingMore: current.loadingMore,
        refreshing: current.refreshing,
        loadMoreFailure: current.loadMoreFailure,
        pending: {
          for (final id in current.pending)
            if (id != member.id) id,
        },
      ),
    );
  }

  void _onRemoved(ExploreMemberRemoved event, Emitter<ExploreState> emit) {
    final current = state;
    if (current is! ExploreLoaded) return;
    emit(
      _loaded(
        current,
        items: [
          for (final item in current.items)
            if (item.id != event.memberId) item,
        ],
        total: current.total > 0 ? current.total - 1 : 0,
        loadingMore: current.loadingMore,
        refreshing: current.refreshing,
        loadMoreFailure: current.loadMoreFailure,
      ),
    );
  }

  @override
  Future<void> close() async {
    await _changes?.cancel();
    return super.close();
  }
}
