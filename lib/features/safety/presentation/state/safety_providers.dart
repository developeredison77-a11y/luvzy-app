import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/customer_api.dart';
import '../../../discovery/presentation/state/discovery_providers.dart';
import '../../../session/session_controller.dart';
import '../../data/safety_models.dart';
import '../../data/safety_repository.dart';

const _pageSize = 20;

/// The text to show for a failed safety request: the server's field message
/// (for example `errors.account` on account closure) before its general one.
String safetyErrorMessage(Object error) {
  if (error is! CustomerApiException) {
    return 'Something went wrong. Please try again.';
  }
  for (final messages in error.fieldErrors.values) {
    if (messages.isNotEmpty && messages.first.trim().isNotEmpty) {
      return messages.first;
    }
  }
  return error.message;
}

@immutable
class BlockedState {
  const BlockedState({
    this.items = const [],
    this.lastPage = 1,
    this.total = 0,
    this.loading = true,
    this.loadingMore = false,
    this.error,
    this.unblocking = const {},
  });
  final List<BlockedMember> items;
  final int lastPage;
  final int total;
  final bool loading;
  final bool loadingMore;
  final String? error;

  /// [BlockedMember.key]s whose unblock request is in flight.
  final Set<String> unblocking;

  /// Page the next "load more" request asks for. Derived from how many
  /// members are held, so that unblocking someone (which pulls later members
  /// forward) never makes a member fall between two pages.
  int get nextPage => items.length ~/ _pageSize + 1;
  bool get hasMore => nextPage <= lastPage && items.length < total;
  bool get isEmpty => !loading && error == null && items.isEmpty;

  BlockedState copyWith({
    List<BlockedMember>? items,
    int? lastPage,
    int? total,
    bool? loading,
    bool? loadingMore,
    Object? error = _keep,
    Set<String>? unblocking,
  }) => BlockedState(
    items: items ?? this.items,
    lastPage: lastPage ?? this.lastPage,
    total: total ?? this.total,
    loading: loading ?? this.loading,
    loadingMore: loadingMore ?? this.loadingMore,
    error: identical(error, _keep) ? this.error : error as String?,
    unblocking: unblocking ?? this.unblocking,
  );
}

const Object _keep = Object();

/// Members the signed-in member blocked, on LUVZY or for messages only
/// (`GET /safety/blocked?include=chat`).
final blockedMembersProvider =
    NotifierProvider.autoDispose<BlockedMembersController, BlockedState>(
      BlockedMembersController.new,
    );

class BlockedMembersController extends AutoDisposeNotifier<BlockedState> {
  int _generation = 0;
  bool _disposed = false;

  @override
  BlockedState build() {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    ref.watch(
      sessionControllerProvider.select((session) => session.isAuthenticated),
    );
    unawaited(Future<void>.microtask(refresh));
    return const BlockedState();
  }

  Future<void> refresh() async {
    final generation = ++_generation;
    state = state.copyWith(loading: true, loadingMore: false, error: null);
    try {
      final page = await ref
          .read(safetyRepositoryProvider)
          .blocked(perPage: _pageSize);
      if (_disposed || generation != _generation) return;
      state = state.copyWith(
        items: page.items,
        lastPage: page.lastPage,
        total: page.total,
        loading: false,
      );
    } on CustomerApiException catch (error) {
      if (_disposed || generation != _generation) return;
      state = state.copyWith(
        items: const [],
        loading: false,
        error: error.message,
      );
    }
  }

  Future<void> loadMore() async {
    if (state.loading || state.loadingMore || !state.hasMore) return;
    final generation = _generation;
    state = state.copyWith(loadingMore: true, error: null);
    try {
      final page = await ref
          .read(safetyRepositoryProvider)
          .blocked(page: state.nextPage, perPage: _pageSize);
      if (_disposed || generation != _generation) return;
      final known = {for (final item in state.items) item.key};
      state = state.copyWith(
        items: [
          ...state.items,
          ...page.items.where((item) => !known.contains(item.key)),
        ],
        lastPage: page.lastPage,
        total: page.total,
        loadingMore: false,
      );
    } on CustomerApiException catch (error) {
      if (_disposed || generation != _generation) return;
      state = state.copyWith(loadingMore: false, error: error.message);
    }
  }

  /// Unblocks [member] in the scope it is listed with. Returns the server's
  /// message on failure, null on success.
  Future<String?> unblock(BlockedMember member) async {
    final key = member.key;
    if (state.unblocking.contains(key)) return null;
    state = state.copyWith(unblocking: {...state.unblocking, key});
    try {
      await ref
          .read(safetyRepositoryProvider)
          .unblock(member.id, scope: member.scope);
    } catch (error) {
      if (_disposed) return null;
      state = state.copyWith(unblocking: {...state.unblocking}..remove(key));
      return safetyErrorMessage(error);
    }
    if (_disposed) return null;
    final remaining = state.items.where((item) => item.key != key);
    state = state.copyWith(
      items: remaining.toList(growable: false),
      total: state.total > 0 ? state.total - 1 : 0,
      unblocking: {...state.unblocking}..remove(key),
    );
    if (member.isChatOnly) {
      // Discovery never hid this member; nothing else to reload.
      if (state.items.isEmpty && state.hasMore) unawaited(refresh());
      return null;
    }
    // The member may be discoverable again. Only lists that are alive need a
    // reload; the others load fresh when they are next opened.
    for (final scope in ExploreScope.values) {
      final list = exploreControllerProvider(scope);
      if (ref.exists(list)) ref.invalidate(list);
    }
    if (ref.exists(activeProfilesProvider)) {
      ref.invalidate(activeProfilesProvider);
    }
    if (state.items.isEmpty && state.hasMore) unawaited(refresh());
    return null;
  }
}
