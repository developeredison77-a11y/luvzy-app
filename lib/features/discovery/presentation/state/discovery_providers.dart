import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/customer_api.dart';
import '../../../session/session_controller.dart';
import '../../data/discovery_models.dart';
import '../../data/discovery_repository.dart';

bool _signedIn(Ref ref) => ref.watch(
  sessionControllerProvider.select((session) => session.isAuthenticated),
);

String _messageOf(Object error) => error is CustomerApiException
    ? error.message
    : 'Something went wrong. Please try again.';

/// Which explore list a controller serves.
enum ExploreScope {
  discover(perPage: 8),
  explore(perPage: 8),
  favorites(perPage: 20, favoritesOnly: true),

  /// Mutual matches: both members liked (or showed interest in) each other.
  matches(perPage: 24, mutualOnly: true);

  const ExploreScope({
    required this.perPage,
    this.favoritesOnly = false,
    this.mutualOnly = false,
  });
  final int perPage;
  final bool favoritesOnly;
  final bool mutualOnly;
}

@immutable
class ExploreState {
  const ExploreState({
    this.filters = const ExploreFilters(),
    this.items = const [],
    this.currentPage = 0,
    this.lastPage = 1,
    this.total = 0,
    this.cities = const [],
    this.interests = const [],
    this.loading = true,
    this.loadingMore = false,
    this.error,
    this.profileIncomplete = false,
  });
  final ExploreFilters filters;
  final List<MemberProfile> items;
  final int currentPage;
  final int lastPage;
  final int total;
  final List<String> cities;
  final List<String> interests;
  final bool loading;
  final bool loadingMore;
  final String? error;

  /// The server answered 403: the member's own profile (date of birth, city)
  /// is not complete enough to browse other members.
  final bool profileIncomplete;

  bool get hasMore => currentPage < lastPage;
  bool get isEmpty => !loading && error == null && items.isEmpty;

  ExploreState copyWith({
    ExploreFilters? filters,
    List<MemberProfile>? items,
    int? currentPage,
    int? lastPage,
    int? total,
    List<String>? cities,
    List<String>? interests,
    bool? loading,
    bool? loadingMore,
    Object? error = _keep,
    bool? profileIncomplete,
  }) => ExploreState(
    filters: filters ?? this.filters,
    items: items ?? this.items,
    currentPage: currentPage ?? this.currentPage,
    lastPage: lastPage ?? this.lastPage,
    total: total ?? this.total,
    cities: cities ?? this.cities,
    interests: interests ?? this.interests,
    loading: loading ?? this.loading,
    loadingMore: loadingMore ?? this.loadingMore,
    error: identical(error, _keep) ? this.error : error as String?,
    profileIncomplete: profileIncomplete ?? this.profileIncomplete,
  );
}

const Object _keep = Object();

final exploreControllerProvider = NotifierProvider.autoDispose
    .family<ExploreController, ExploreState, ExploreScope>(
      ExploreController.new,
    );

class ExploreController
    extends AutoDisposeFamilyNotifier<ExploreState, ExploreScope> {
  int _generation = 0;

  @override
  ExploreState build(ExploreScope arg) {
    _signedIn(ref);
    unawaited(Future<void>.microtask(refresh));
    return const ExploreState();
  }

  Future<void> refresh() => _load(state.filters);

  Future<void> setFilters(ExploreFilters filters) => _load(filters);

  Future<void> _load(ExploreFilters filters) async {
    final generation = ++_generation;
    state = state.copyWith(
      filters: filters,
      loading: true,
      loadingMore: false,
      error: null,
      profileIncomplete: false,
    );
    try {
      final page = await ref
          .read(discoveryRepositoryProvider)
          .explore(
            filters,
            perPage: arg.perPage,
            favoritesOnly: arg.favoritesOnly,
            mutualOnly: arg.mutualOnly,
          );
      if (generation != _generation) return;
      state = state.copyWith(
        items: page.items,
        currentPage: page.currentPage,
        lastPage: page.lastPage,
        total: page.total,
        cities: page.cities,
        interests: page.interests,
        loading: false,
      );
    } on CustomerApiException catch (error) {
      if (generation != _generation) return;
      state = state.copyWith(
        items: const [],
        loading: false,
        error: error.message,
        profileIncomplete: error.statusCode == 403,
      );
    }
  }

  Future<void> loadMore() async {
    if (state.loading || state.loadingMore || !state.hasMore) return;
    final generation = _generation;
    state = state.copyWith(loadingMore: true, error: null);
    try {
      final page = await ref
          .read(discoveryRepositoryProvider)
          .explore(
            state.filters,
            page: state.currentPage + 1,
            perPage: arg.perPage,
            favoritesOnly: arg.favoritesOnly,
            mutualOnly: arg.mutualOnly,
          );
      if (generation != _generation) return;
      final known = {for (final item in state.items) item.id};
      state = state.copyWith(
        items: [
          ...state.items,
          ...page.items.where((item) => !known.contains(item.id)),
        ],
        currentPage: page.currentPage,
        lastPage: page.lastPage,
        total: page.total,
        loadingMore: false,
      );
    } on CustomerApiException catch (error) {
      if (generation != _generation) return;
      state = state.copyWith(loadingMore: false, error: error.message);
    }
  }

  /// Drops a profile locally (after blocking it).
  void remove(int id) {
    state = state.copyWith(
      items: state.items.where((item) => item.id != id).toList(),
      total: state.total > 0 ? state.total - 1 : 0,
    );
  }
}

/// `GET /home/profiles/{id}` (includes whether the member liked / sent
/// interest to this profile).
final profileDetailProvider = FutureProvider.autoDispose
    .family<ProfileDetail, int>((ref, id) {
      _signedIn(ref);
      return ref.watch(discoveryRepositoryProvider).profile(id);
    });

@immutable
class InteractionFlags {
  const InteractionFlags({
    this.liked,
    this.interested,
    this.following,
    this.blocked,
  });
  final bool? liked;
  final bool? interested;
  final bool? following;
  final bool? blocked;

  InteractionFlags copyWith(InteractionType type, bool value) =>
      InteractionFlags(
        liked: type == InteractionType.like ? value : liked,
        interested: type == InteractionType.interest ? value : interested,
        following: type == InteractionType.follow ? value : following,
        blocked: type == InteractionType.block ? value : blocked,
      );
}

/// Like / interest / follow / block toggles made in this session, keyed by
/// member id. The server only reports like and interest state on the profile
/// detail endpoint, so everything else starts unknown until the member acts.
final interactionsProvider =
    NotifierProvider<InteractionsController, Map<int, InteractionFlags>>(
      InteractionsController.new,
    );

class InteractionsController extends Notifier<Map<int, InteractionFlags>> {
  @override
  Map<int, InteractionFlags> build() {
    _signedIn(ref);
    return const {};
  }

  /// Applies [active] immediately and reverts if the server refuses. Returns
  /// the server's message on failure, null on success.
  Future<String?> set(int id, InteractionType type, bool active) async {
    final before = state[id] ?? const InteractionFlags();
    state = {...state, id: before.copyWith(type, active)};
    try {
      await ref
          .read(discoveryRepositoryProvider)
          .setInteraction(id, type, active);
      return null;
    } catch (error) {
      state = {...state, id: _revert(id, type, before)};
      return _messageOf(error);
    }
  }

  /// One "interested" state, as on the website: sending saves a `like` for a
  /// girl's profile and an `interest` for a boy's; withdrawing removes both.
  /// [liked] and [interestSent] are the member's current state. Returns the
  /// server's message on failure, null on success.
  Future<String?> setInterested(
    MemberProfile person, {
    required bool liked,
    required bool interestSent,
    required bool interested,
  }) async {
    if (interested) {
      return set(
        person.id,
        person.role == 'girl' ? InteractionType.like : InteractionType.interest,
        true,
      );
    }
    if (interestSent) {
      final error = await set(person.id, InteractionType.interest, false);
      if (error != null) return error;
    }
    if (liked) return set(person.id, InteractionType.like, false);
    return null;
  }

  InteractionFlags _revert(int id, InteractionType type, InteractionFlags old) {
    final now = state[id] ?? old;
    return switch (type) {
      InteractionType.like => InteractionFlags(
        liked: old.liked,
        interested: now.interested,
        following: now.following,
        blocked: now.blocked,
      ),
      InteractionType.interest => InteractionFlags(
        liked: now.liked,
        interested: old.interested,
        following: now.following,
        blocked: now.blocked,
      ),
      InteractionType.follow => InteractionFlags(
        liked: now.liked,
        interested: now.interested,
        following: old.following,
        blocked: now.blocked,
      ),
      InteractionType.block => InteractionFlags(
        liked: now.liked,
        interested: now.interested,
        following: now.following,
        blocked: old.blocked,
      ),
    };
  }
}

@immutable
class LikesReceivedState {
  const LikesReceivedState({
    this.query = '',
    this.items = const [],
    this.currentPage = 0,
    this.lastPage = 1,
    this.total = 0,
    this.loading = true,
    this.loadingMore = false,
    this.error,
    this.moreError,
    this.profileIncomplete = false,
  });
  final String query;
  final List<ReceivedLike> items;
  final int currentPage;
  final int lastPage;
  final int total;
  final bool loading;
  final bool loadingMore;

  /// Why the list could not be loaded.
  final String? error;

  /// Why the next page could not be loaded (the list stays on screen).
  final String? moreError;

  /// The server answered 403: the member's own profile is not complete.
  final bool profileIncomplete;

  bool get hasMore => currentPage < lastPage;
  bool get isEmpty => !loading && error == null && items.isEmpty;

  LikesReceivedState copyWith({
    String? query,
    List<ReceivedLike>? items,
    int? currentPage,
    int? lastPage,
    int? total,
    bool? loading,
    bool? loadingMore,
    Object? error = _keep,
    Object? moreError = _keep,
    bool? profileIncomplete,
  }) => LikesReceivedState(
    query: query ?? this.query,
    items: items ?? this.items,
    currentPage: currentPage ?? this.currentPage,
    lastPage: lastPage ?? this.lastPage,
    total: total ?? this.total,
    loading: loading ?? this.loading,
    loadingMore: loadingMore ?? this.loadingMore,
    error: identical(error, _keep) ? this.error : error as String?,
    moreError: identical(moreError, _keep)
        ? this.moreError
        : moreError as String?,
    profileIncomplete: profileIncomplete ?? this.profileIncomplete,
  );
}

/// Members who liked the signed-in member or showed interest in them
/// (`GET /home/likes-received`), newest first.
final likesReceivedProvider =
    NotifierProvider.autoDispose<LikesReceivedController, LikesReceivedState>(
      LikesReceivedController.new,
    );

class LikesReceivedController extends AutoDisposeNotifier<LikesReceivedState> {
  static const pageSize = 24;
  int _generation = 0;
  bool _disposed = false;

  @override
  LikesReceivedState build() {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    _signedIn(ref);
    unawaited(Future<void>.microtask(refresh));
    return const LikesReceivedState();
  }

  Future<void> refresh() => setQuery(state.query);

  /// Loads the first page for [query]. A failed reload of the same search
  /// keeps the list that is on screen, as the website does.
  Future<void> setQuery(String query) async {
    final generation = ++_generation;
    final sameSearch =
        query.trim() == state.query.trim() &&
        state.error == null &&
        state.currentPage > 0;
    state = state.copyWith(
      query: query,
      loading: true,
      loadingMore: false,
      error: null,
      moreError: null,
      profileIncomplete: false,
    );
    try {
      final page = await ref
          .read(discoveryRepositoryProvider)
          .likesReceived(perPage: pageSize, query: query);
      if (_disposed || generation != _generation) return;
      state = state.copyWith(
        items: page.items,
        currentPage: page.currentPage,
        lastPage: page.lastPage,
        total: page.total,
        loading: false,
      );
    } on CustomerApiException catch (error) {
      if (_disposed || generation != _generation) return;
      if (sameSearch && error.statusCode != 403) {
        state = state.copyWith(loading: false, moreError: error.message);
        return;
      }
      state = state.copyWith(
        items: const [],
        currentPage: 0,
        lastPage: 1,
        total: 0,
        loading: false,
        error: error.message,
        profileIncomplete: error.statusCode == 403,
      );
    }
  }

  Future<void> loadMore() async {
    if (state.loading || state.loadingMore || !state.hasMore) return;
    final generation = _generation;
    state = state.copyWith(loadingMore: true, moreError: null);
    try {
      final page = await ref
          .read(discoveryRepositoryProvider)
          .likesReceived(
            page: state.currentPage + 1,
            perPage: pageSize,
            query: state.query,
          );
      if (_disposed || generation != _generation) return;
      // A like that arrived meanwhile can shift pages; never list a member
      // twice.
      final known = {for (final item in state.items) item.profile.id};
      state = state.copyWith(
        items: [
          ...state.items,
          ...page.items.where((item) => !known.contains(item.profile.id)),
        ],
        currentPage: page.currentPage,
        lastPage: page.lastPage,
        total: page.total,
        loadingMore: false,
      );
    } on CustomerApiException catch (error) {
      if (_disposed || generation != _generation) return;
      state = state.copyWith(loadingMore: false, moreError: error.message);
    }
  }
}

/// Online members for the Home strip and the Calls tab.
final activeProfilesProvider =
    AsyncNotifierProvider.autoDispose<
      ActiveProfilesNotifier,
      ActiveProfilesResult
    >(ActiveProfilesNotifier.new);

class ActiveProfilesNotifier
    extends AutoDisposeAsyncNotifier<ActiveProfilesResult> {
  @override
  Future<ActiveProfilesResult> build() async {
    if (!_signedIn(ref)) {
      return const ActiveProfilesResult(profiles: [], online: 0);
    }
    return ref.read(discoveryRepositoryProvider).activeProfiles();
  }

  /// Sends or withdraws interest. Returns the server message on failure.
  Future<String?> setInterest(String key, bool active) async {
    final before = state.valueOrNull;
    if (before == null) return null;
    _replace(key, (p) => p.copyWith(interested: active));
    try {
      await ref
          .read(discoveryRepositoryProvider)
          .setActiveProfileInterest(key, active);
      return null;
    } catch (error) {
      _replace(key, (p) => p.copyWith(interested: !active));
      return _messageOf(error);
    }
  }

  void _replace(String key, ActiveProfile Function(ActiveProfile) change) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(
      ActiveProfilesResult(
        online: current.online,
        profiles: [
          for (final p in current.profiles) p.profileKey == key ? change(p) : p,
        ],
      ),
    );
  }
}
