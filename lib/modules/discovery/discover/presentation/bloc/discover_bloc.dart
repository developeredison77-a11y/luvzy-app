import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../auth/domain/usecases/get_current_account.dart';
import '../../../domain/entities/explore.dart';
import '../../../domain/entities/interaction.dart';
import '../../../domain/entities/member_profile.dart';
import '../../../domain/usecases/explore_members.dart';
import '../../../domain/usecases/set_interaction.dart';
import '../../../domain/usecases/watch_discovery_changes.dart';
import 'discover_event.dart';
import 'discover_state.dart';

/// The Discover deck: members to swipe through. Boys like (or pass), girls
/// send interest. Pass is remembered for this visit only.
class DiscoverBloc extends Bloc<DiscoverEvent, DiscoverState> {
  DiscoverBloc({
    required ExploreMembers exploreMembers,
    required SetInteraction setInteraction,
    required GetCurrentAccount getCurrentAccount,
    required WatchDiscoveryChanges watchChanges,
  }) : _exploreMembers = exploreMembers,
       _setInteraction = setInteraction,
       _getCurrentAccount = getCurrentAccount,
       _watchChanges = watchChanges,
       super(const DiscoverInitial()) {
    on<DiscoverStarted>(_onStarted);
    on<DiscoverRetried>((event, emit) => _loadFirst(emit, showLoading: true));
    on<DiscoverRefreshRequested>(_onRefresh);
    on<DiscoverLoadMoreRequested>(_onLoadMore);
    on<DiscoverPassed>(_onPassed);
    on<DiscoverLiked>(_onLiked);
    on<DiscoverInterestToggled>(_onInterest);
    on<DiscoverMemberRemoved>(_onRemoved);
  }

  final ExploreMembers _exploreMembers;
  final SetInteraction _setInteraction;
  final GetCurrentAccount _getCurrentAccount;
  final WatchDiscoveryChanges _watchChanges;

  StreamSubscription<void>? _changes;
  bool _started = false;
  bool _viewerIsGirl = false;
  int _currentPage = 0;
  int _lastPage = 1;
  int _serial = 0;
  final Set<int> _passed = {};
  final Set<int> _liked = {};
  final Set<int> _interested = {};

  /// Bumped by every first-page load; older answers are dropped.
  int _generation = 0;

  DiscoverLoaded _loaded(
    List<MemberProfile> items, {
    bool loadingMore = false,
    Set<int> pending = const {},
  }) => DiscoverLoaded(
    items: items,
    passed: {..._passed},
    liked: {..._liked},
    interested: {..._interested},
    hasMore: _currentPage < _lastPage,
    viewerIsGirl: _viewerIsGirl,
    loadingMore: loadingMore,
    pending: pending,
  );

  void _learn(Iterable<MemberProfile> members) {
    for (final member in members) {
      if (member.liked == true) _liked.add(member.id);
      if (member.interestSent == true) _interested.add(member.id);
    }
  }

  Future<void> _onStarted(
    DiscoverStarted event,
    Emitter<DiscoverState> emit,
  ) async {
    if (_started) return;
    _started = true;
    _changes = _watchChanges().listen(
      (_) => add(const DiscoverRefreshRequested()),
    );
    try {
      _viewerIsGirl = (await _getCurrentAccount()).isGirl;
    } on Failure {
      // Boys' actions are the default.
    }
    await _loadFirst(emit, showLoading: true);
  }

  Future<void> _onRefresh(
    DiscoverRefreshRequested event,
    Emitter<DiscoverState> emit,
  ) async {
    try {
      if (_started) {
        await _loadFirst(emit, showLoading: state is! DiscoverLoaded);
      }
    } finally {
      final done = event.done;
      if (done != null && !done.isCompleted) done.complete();
    }
  }

  Future<void> _loadFirst(
    Emitter<DiscoverState> emit, {
    required bool showLoading,
  }) async {
    final generation = ++_generation;
    if (showLoading) emit(const DiscoverLoading());
    try {
      final page = await _exploreMembers(scope: ExploreScope.all);
      if (generation != _generation) return;
      _currentPage = page.currentPage;
      _lastPage = page.lastPage;
      _learn(page.items);
      final current = state;
      emit(
        _loaded(
          page.items,
          pending: current is DiscoverLoaded ? current.pending : const {},
        ),
      );
      _loadMoreIfDeckEmpty();
    } on Failure catch (failure) {
      if (generation != _generation) return;
      // A failed background reload keeps the deck on screen.
      if (state is! DiscoverLoaded) emit(DiscoverFailure(failure));
    }
  }

  /// Everything loaded so far was passed: fetch the next page.
  void _loadMoreIfDeckEmpty() {
    final current = state;
    if (current is DiscoverLoaded &&
        current.deck.isEmpty &&
        current.hasMore &&
        !current.loadingMore) {
      add(const DiscoverLoadMoreRequested());
    }
  }

  Future<void> _onLoadMore(
    DiscoverLoadMoreRequested event,
    Emitter<DiscoverState> emit,
  ) async {
    final start = state;
    if (start is! DiscoverLoaded || start.loadingMore || !start.hasMore) return;
    final generation = _generation;
    emit(_loaded(start.items, loadingMore: true, pending: start.pending));
    try {
      final page = await _exploreMembers(
        scope: ExploreScope.all,
        page: _currentPage + 1,
      );
      final current = state;
      if (generation != _generation || current is! DiscoverLoaded) return;
      _currentPage = page.currentPage;
      _lastPage = page.lastPage;
      _learn(page.items);
      final known = {for (final item in current.items) item.id};
      emit(
        _loaded([
          ...current.items,
          ...page.items.where((item) => !known.contains(item.id)),
        ], pending: current.pending),
      );
      _loadMoreIfDeckEmpty();
    } on Failure {
      final current = state;
      if (current is! DiscoverLoaded) return;
      // The deck stays; the next swipe near its end tries again.
      emit(_loaded(current.items, pending: current.pending));
    }
  }

  void _onPassed(DiscoverPassed event, Emitter<DiscoverState> emit) {
    final current = state;
    if (current is! DiscoverLoaded) return;
    _passed.add(event.member.id);
    final next = _loaded(
      current.items,
      loadingMore: current.loadingMore,
      pending: current.pending,
    );
    emit(
      DiscoverNotice.of(
        next,
        DiscoverNoticeKind.skipped,
        event.member.name,
        ++_serial,
      ),
    );
    _loadMoreIfDeckEmpty();
  }

  Future<void> _onLiked(
    DiscoverLiked event,
    Emitter<DiscoverState> emit,
  ) async {
    final member = event.member;
    final start = state;
    if (start is! DiscoverLoaded || start.pending.contains(member.id)) return;
    if (_liked.contains(member.id)) {
      emit(
        DiscoverNotice.of(
          start,
          DiscoverNoticeKind.alreadyLiked,
          member.name,
          ++_serial,
        ),
      );
      return;
    }
    await _interact(
      emit,
      member,
      InteractionType.like,
      active: true,
      onDone: () {
        _liked.add(member.id);
        return DiscoverNoticeKind.liked;
      },
    );
  }

  Future<void> _onInterest(
    DiscoverInterestToggled event,
    Emitter<DiscoverState> emit,
  ) async {
    final member = event.member;
    final start = state;
    if (start is! DiscoverLoaded || start.pending.contains(member.id)) return;
    final active = !_interested.contains(member.id);
    await _interact(
      emit,
      member,
      InteractionType.interest,
      active: active,
      onDone: () {
        active ? _interested.add(member.id) : _interested.remove(member.id);
        return active
            ? DiscoverNoticeKind.interestSent
            : DiscoverNoticeKind.interestWithdrawn;
      },
    );
  }

  Future<void> _interact(
    Emitter<DiscoverState> emit,
    MemberProfile member,
    InteractionType type, {
    required bool active,
    required DiscoverNoticeKind Function() onDone,
  }) async {
    final start = state;
    if (start is! DiscoverLoaded) return;
    emit(
      _loaded(
        start.items,
        loadingMore: start.loadingMore,
        pending: {...start.pending, member.id},
      ),
    );
    try {
      await _setInteraction(member.id, type, active: active);
    } on Failure catch (failure) {
      final current = state;
      if (current is! DiscoverLoaded) return;
      emit(
        DiscoverActionFailed.of(
          _loaded(
            current.items,
            loadingMore: current.loadingMore,
            pending: {
              for (final id in current.pending)
                if (id != member.id) id,
            },
          ),
          failure,
        ),
      );
      return;
    }
    final kind = onDone();
    final current = state;
    if (current is! DiscoverLoaded) return;
    emit(
      DiscoverNotice.of(
        _loaded(
          current.items,
          loadingMore: current.loadingMore,
          pending: {
            for (final id in current.pending)
              if (id != member.id) id,
          },
        ),
        kind,
        member.name,
        ++_serial,
      ),
    );
  }

  void _onRemoved(DiscoverMemberRemoved event, Emitter<DiscoverState> emit) {
    final current = state;
    if (current is! DiscoverLoaded) return;
    emit(
      _loaded(
        [
          for (final item in current.items)
            if (item.id != event.memberId) item,
        ],
        loadingMore: current.loadingMore,
        pending: current.pending,
      ),
    );
    _loadMoreIfDeckEmpty();
  }

  @override
  Future<void> close() async {
    await _changes?.cancel();
    return super.close();
  }
}
