import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/lifecycle/app_lifecycle.dart';
import '../../../../../core/pagination/paginator.dart';
import '../../../../auth/domain/usecases/get_current_account.dart';
import '../../../domain/entities/explore.dart';
import '../../../domain/entities/member_presence.dart';
import '../../../domain/entities/member_profile.dart';
import '../../../domain/usecases/explore_members.dart';
import '../../../domain/usecases/set_member_interested.dart';
import '../../../domain/usecases/watch_discovery_changes.dart';
import '../../../domain/usecases/watch_member_presence.dart';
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
    required WatchDiscoveryChanges watchChanges,
    required WatchMemberPresence watchPresence,
    GetCurrentAccount? getCurrentAccount,
    AppLifecycle? lifecycle,
    bool Function()? reopenPending,
  }) : _scope = scope,
       _lifecycle = lifecycle,
       _reopenPending = reopenPending,
       _getCurrentAccount = getCurrentAccount,
       _exploreMembers = exploreMembers,
       _setInterested = setInterested,
       _watchChanges = watchChanges,
       _watchPresence = watchPresence,
       _pager = Paginator(keyOf: (member) => member.id, perPage: scope.perPage),
       super(ExploreInitial(scope: scope, filters: const ExploreFilters())) {
    on<ExploreStarted>(_onStarted);
    on<ExploreRetried>((event, emit) => _loadFirst(emit, showLoading: true));
    on<ExploreRefreshRequested>(_onRefresh);
    on<ExploreFiltersChanged>(_onFilters);
    on<ExploreFiltersCleared>(_onCleared);
    on<ExploreScopeChanged>(_onScope);
    on<ExploreLoadMoreRequested>(_onLoadMore);
    on<ExploreLoadMoreRetried>(_onLoadMoreRetried);
    on<ExploreChangesArrived>(_onChanges);
    on<ExplorePresenceArrived>(_onPresence);
    on<ExploreInterestWithdrawn>(_onWithdraw);
    on<ExploreMemberRemoved>(_onRemoved);
    on<ExploreInterestToggled>(_onToggle);
  }

  final ExploreMembers _exploreMembers;
  final SetMemberInterested _setInterested;
  final WatchDiscoveryChanges _watchChanges;
  final WatchMemberPresence _watchPresence;
  final GetCurrentAccount? _getCurrentAccount;
  final AppLifecycle? _lifecycle;

  /// Whether the hub will announce a reconnect that reloads every watcher
  /// (it closed the socket in the background); null: never.
  final bool Function()? _reopenPending;

  /// A girl browsing boys; known after [ExploreStarted].
  bool _viewerIsGirl = false;

  /// The loaded rows and the paging state. Explore's two scopes share a page
  /// size, so one paginator serves a scope switch.
  final Paginator<MemberProfile, int> _pager;

  ExploreScope _scope;
  ExploreFilters _filters = const ExploreFilters();
  List<String> _cities = const [];
  List<String> _interests = const [];
  bool _started = false;
  StreamSubscription<void>? _changes;
  StreamSubscription<void>? _presenceHints;
  StreamSubscription<bool>? _foreground;

  /// A hint arrived while the app was in the background.
  bool _stale = false;
  StreamSubscription<List<MemberPresence>>? _presence;

  /// Members whose interest is being changed.
  final Set<int> _pending = {};

  /// Bumped by every first-page load; older answers (first page, next page or
  /// realtime merge) are dropped.
  int _generation = 0;

  /// A first-page load is in flight; the old rows stay until it answers.
  bool _firstInFlight = false;

  /// The in-flight first-page load restarts the list for new filters.
  bool _restarting = false;

  /// A background reload failed; the footer offers a retry.
  Failure? _reloadFailure;

  Future<void> _onStarted(
    ExploreStarted event,
    Emitter<ExploreState> emit,
  ) async {
    if (_started) return;
    _started = true;
    // A batch that only reports a presence change is patched in place (see
    // [_onPresence]); the first-page reload is skipped for it...
    _changes = _watchChanges(
      excludePresenceOnly: true,
    ).listen((_) => _onHint());
    // ...except in the online-only lists, where a member who just came online
    // is not loaded and only the page-one merge adds her.
    _presenceHints = _watchChanges.presenceOnly().listen((_) {
      if (_scope == ExploreScope.online || _scope == ExploreScope.onlineNow) {
        _onHint();
      }
    });
    // In the background a hint only marks the list stale; coming back merges
    // the first page once.
    _foreground = _lifecycle?.changes.listen((foreground) {
      if (foreground &&
          _stale &&
          !isClosed &&
          !(_reopenPending?.call() ?? false)) {
        _stale = false;
        add(const ExploreChangesArrived());
      }
    });
    _presence = _watchPresence().listen(
      (changes) => add(ExplorePresenceArrived(changes)),
    );
    final getCurrentAccount = _getCurrentAccount;
    if (getCurrentAccount != null) {
      try {
        _viewerIsGirl = (await getCurrentAccount()).isGirl;
      } on Object {
        // Unknown role: keep every filter.
      }
    }
    await _loadFirst(emit, showLoading: true);
  }

  /// A realtime hint: merge the first page now, or once the app is back in
  /// the foreground.
  void _onHint() {
    if (_lifecycle?.isForeground ?? true) {
      _stale = false;
      add(const ExploreChangesArrived());
    } else {
      _stale = true;
    }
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

  Future<void> _onCleared(
    ExploreFiltersCleared event,
    Emitter<ExploreState> emit,
  ) async {
    final cleared = ExploreFilters(sort: _filters.sort);
    final leavesOnline = _scope == ExploreScope.online;
    if (cleared == _filters && !leavesOnline) return;
    _filters = cleared;
    if (leavesOnline) _scope = ExploreScope.all;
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
    if (state is ExploreLoaded) {
      _restarting = true;
      _reloadFailure = null;
      emit(_loaded());
      await _loadFirst(emit, showLoading: false);
    } else {
      await _loadFirst(emit, showLoading: true);
    }
  }

  /// The state for what the paginator holds now.
  ExploreLoaded _loaded() => ExploreLoaded(
    scope: _scope,
    filters: _filters,
    viewerIsGirl: _viewerIsGirl,
    items: _pager.items,
    hasMore: _pager.hasMore,
    total: _pager.total ?? 0,
    cities: _cities,
    interests: _interests,
    refreshing: _restarting,
    loadingMore: !_restarting && _pager.loadingMore,
    loadMoreFailure: _restarting
        ? null
        : _reloadFailure ?? _pager.failure as Failure?,
    pending: Set.unmodifiable(_pending),
  );

  /// An action failed: the list is unchanged.
  ExploreActionFailed _actionFailed(Failure failure) {
    final now = _loaded();
    return ExploreActionFailed(
      failure: failure,
      scope: now.scope,
      filters: now.filters,
      viewerIsGirl: now.viewerIsGirl,
      items: now.items,
      hasMore: now.hasMore,
      total: now.total,
      cities: now.cities,
      interests: now.interests,
      refreshing: now.refreshing,
      loadingMore: now.loadingMore,
      loadMoreFailure: now.loadMoreFailure,
      pending: now.pending,
    );
  }

  ExploreInterestChanged _interestChanged(
    MemberProfile member, {
    required bool interested,
  }) {
    final now = _loaded();
    return ExploreInterestChanged(
      member: member,
      interested: interested,
      scope: now.scope,
      filters: now.filters,
      viewerIsGirl: now.viewerIsGirl,
      items: now.items,
      hasMore: now.hasMore,
      total: now.total,
      cities: now.cities,
      interests: now.interests,
      refreshing: now.refreshing,
      loadingMore: now.loadingMore,
      loadMoreFailure: now.loadMoreFailure,
      pending: now.pending,
    );
  }

  Future<void> _loadFirst(
    Emitter<ExploreState> emit, {
    required bool showLoading,
  }) async {
    final generation = ++_generation;
    _firstInFlight = true;
    if (showLoading) {
      emit(
        ExploreLoading(
          scope: _scope,
          filters: _filters,
          viewerIsGirl: _viewerIsGirl,
        ),
      );
    }
    try {
      final page = await _exploreMembers(scope: _scope, filters: _filters);
      if (generation != _generation) return;
      _firstInFlight = false;
      _restarting = false;
      _reloadFailure = null;
      _pager.applyFirst(_pager.reset(), page);
      _cities = page.cities;
      _interests = page.interests;
      emit(_loaded());
    } on Failure catch (failure) {
      if (generation != _generation) return;
      _firstInFlight = false;
      final restarting = _restarting;
      _restarting = false;
      if (state is ExploreLoaded && !restarting) {
        // A failed background reload keeps the list on screen.
        _reloadFailure = failure;
        emit(_loaded());
      } else {
        _pager.reset();
        _pending.clear();
        emit(
          ExploreFailure(
            failure: failure,
            scope: _scope,
            filters: _filters,
            viewerIsGirl: _viewerIsGirl,
          ),
        );
      }
    }
  }

  Future<void> _onLoadMore(
    ExploreLoadMoreRequested event,
    Emitter<ExploreState> emit,
  ) async {
    if (_reloadFailure != null) return;
    await _loadNext(emit, retry: false);
  }

  Future<void> _onLoadMoreRetried(
    ExploreLoadMoreRetried event,
    Emitter<ExploreState> emit,
  ) async {
    if (state is! ExploreLoaded || _firstInFlight) return;
    if (_reloadFailure != null) {
      await _loadFirst(emit, showLoading: false);
      return;
    }
    await _loadNext(emit, retry: true);
  }

  Future<void> _loadNext(
    Emitter<ExploreState> emit, {
    required bool retry,
  }) async {
    if (state is! ExploreLoaded || _firstInFlight) return;
    final request = _pager.beginNext(retry: retry);
    if (request == null) return;
    final generation = _generation;
    emit(_loaded());
    try {
      final page = await _exploreMembers(
        scope: _scope,
        filters: _filters,
        page: request.page,
      );
      if (generation != _generation) return _dropStale(request);
      if (_pager.completeNext(request, page)) emit(_loaded());
    } on Failure catch (failure) {
      if (generation != _generation) return _dropStale(request);
      if (_pager.failNext(request, failure)) emit(_loaded());
    }
  }

  /// The filters changed while a page was on its way: free the paginator.
  void _dropStale(PageRequest request) {
    if (_pager.failNext(request, 'stale')) _pager.clearFailure();
  }

  /// A realtime change: merge a fresh page one into the loaded list. Rows
  /// below it stay; a failure is ignored.
  Future<void> _onChanges(
    ExploreChangesArrived event,
    Emitter<ExploreState> emit,
  ) async {
    if (!_started) return;
    final current = state;
    if (current is ExploreFailure) {
      await _loadFirst(emit, showLoading: true);
      return;
    }
    if (current is! ExploreLoaded || _firstInFlight) return;
    final head = _pager.beginHead();
    final generation = _generation;
    try {
      final page = await _exploreMembers(scope: _scope, filters: _filters);
      if (generation != _generation) return;
      if (!_pager.completeHead(head, page)) return;
      _cities = page.cities;
      _interests = page.interests;
      if (state is ExploreLoaded) emit(_loaded());
    } on Failure {
      _pager.failHead(head);
    }
  }

  /// A presence batch: patch the loaded rows in place, wherever they are.
  /// Online-only lists drop members who went offline (the server list shrinks
  /// too, so later pages shift). A member who came online but is not loaded
  /// is not added; the page-one merge of the same change does that.
  void _onPresence(ExplorePresenceArrived event, Emitter<ExploreState> emit) {
    if (state is! ExploreLoaded) return;
    final online = {
      for (final change in event.changes) change.id: change.online,
    };
    final onlineOnly =
        _scope == ExploreScope.online || _scope == ExploreScope.onlineNow;
    var changed = false;
    if (onlineOnly) {
      final removed = _pager.removeWhere(
        (item) => online[item.id] == false,
        serverSide: true,
      );
      if (removed > 0) changed = true;
    }
    final patched = _pager.patchWhere((item) {
      final now = online[item.id];
      return now != null && now != item.online;
    }, (item) => item.withOnline(online[item.id]!));
    if (patched > 0) changed = true;
    if (changed) emit(_loaded());
  }

  Future<void> _onWithdraw(
    ExploreInterestWithdrawn event,
    Emitter<ExploreState> emit,
  ) async {
    final member = event.member;
    if (state is! ExploreLoaded || _pending.contains(member.id)) return;
    _pending.add(member.id);
    emit(_loaded());
    try {
      await _setInterested(
        member,
        liked: member.liked ?? true,
        interestSent: member.interestSent ?? false,
        interested: false,
      );
    } on Failure catch (failure) {
      _pending.remove(member.id);
      if (state is ExploreLoaded) emit(_actionFailed(failure));
      return;
    }
    _pending.remove(member.id);
    if (state is! ExploreLoaded) return;
    // The server drops the row too, so later pages shift up.
    _pager.removeWhere((item) => item.id == member.id);
    emit(_interestChanged(member, interested: false));
  }

  Future<void> _onToggle(
    ExploreInterestToggled event,
    Emitter<ExploreState> emit,
  ) async {
    final member = event.member;
    if (state is! ExploreLoaded || _pending.contains(member.id)) return;
    final liked = member.liked ?? false;
    final interestSent = member.interestSent ?? false;
    final interested = !(liked || interestSent);
    _pending.add(member.id);
    emit(_loaded());
    try {
      await _setInterested(
        member,
        liked: liked,
        interestSent: interestSent,
        interested: interested,
      );
    } on Failure catch (failure) {
      _pending.remove(member.id);
      if (state is ExploreLoaded) emit(_actionFailed(failure));
      return;
    }
    _pending.remove(member.id);
    if (state is! ExploreLoaded) return;
    _pager.patchWhere(
      (item) => item.id == member.id,
      (item) => MemberProfile(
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
      ),
    );
    emit(_interestChanged(member, interested: interested));
  }

  void _onRemoved(ExploreMemberRemoved event, Emitter<ExploreState> emit) {
    if (state is! ExploreLoaded) return;
    _pager.removeWhere((item) => item.id == event.memberId);
    emit(_loaded());
  }

  @override
  Future<void> close() async {
    await _changes?.cancel();
    await _presenceHints?.cancel();
    await _foreground?.cancel();
    await _presence?.cancel();
    return super.close();
  }
}
