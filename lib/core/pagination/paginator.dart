import 'paged.dart';

/// What went wrong the last time the [Paginator] talked to the server.
enum PaginationFailureKind {
  /// Loading the next page failed. Retry with `beginNext(retry: true)`.
  nextPage,

  /// A user-visible refresh of the head failed. Retry with
  /// `beginHead(retry: true)`.
  refresh,
}

/// How [Paginator.completeHead] combines a fresh page 1 with rows that were
/// already loaded below it.
enum HeadMerge {
  /// New list = fresh page 1, then the old rows that follow the last fresh
  /// row that is also in the old list, minus anything in the fresh page.
  ///
  /// Rows inserted at the top push old rows down and none is lost. Rows
  /// removed from the head disappear. Old rows that sat above the anchor and
  /// are not in the fresh page are dropped. If no fresh row is in the old
  /// list this falls back to [union].
  anchored,

  /// New list = fresh page 1, then every old row not in the fresh page.
  ///
  /// Nothing is ever lost and rows that moved to the top are moved. Rows that
  /// were removed on the server stay until the next full reset.
  union,
}

/// Ticket for a next-page request. Pass it back to
/// [Paginator.completeNext] or [Paginator.failNext].
final class PageRequest {
  const PageRequest._(this.page, this.generation, this._removedConsumed);

  /// Page number to ask the server for.
  final int page;

  /// Generation of the paginator when the request started.
  final int generation;

  final int _removedConsumed;
}

/// Ticket for a head (page 1) request. Pass it back to
/// [Paginator.completeHead], [Paginator.failHead] or
/// [Paginator.failRefresh].
final class HeadRequest {
  const HeadRequest._(this.generation, this._seq);

  /// Generation of the paginator when the request started.
  final int generation;

  final int _seq;
}

/// Pure-Dart state machine for an infinitely scrolling, page-number based
/// list. A bloc keeps one privately and builds immutable states from its
/// snapshots; the paginator holds no stream and no Flutter dependency.
///
/// Flow:
/// 1. `final gen = reset();` on first load, filter change or pull-to-refresh,
///    then fetch page 1 and call [applyFirst].
/// 2. On scroll: `final req = beginNext();` If it is not `null`, fetch
///    `req.page` and call [completeNext] or [failNext].
/// 3. On a realtime change: `final head = beginHead();` fetch page 1 and call
///    [completeHead] (or [failHead] to ignore the error silently,
///    [failRefresh] to show it).
/// 4. After each call read [items], [hasMore], [loadingMore], [failure], and
///    so on, and emit a state.
///
/// Rules:
/// * Rows are unique by `keyOf`. Appending never replaces an existing row.
/// * Responses from before the latest [reset] are dropped (generation token).
///   Among head requests the last one started wins.
/// * Only one next-page request is in flight at a time.
/// * Rows removed with [removeWhere] shift server pages. The next request goes
///   to `max(1, nextPage - ceil(removed / perPage))`; the dedupe makes the
///   overlap harmless. The page number still advances after every response,
///   so loading never loops.
class Paginator<T, K> {
  /// Creates a paginator.
  ///
  /// [keyOf] gives the unique key of a row. [perPage] is the page size the
  /// server uses. [headMerge] picks the default merge for [completeHead].
  Paginator({
    required K Function(T item) keyOf,
    required this.perPage,
    this.headMerge = HeadMerge.anchored,
  }) : _keyOf = keyOf,
       assert(perPage > 0, 'perPage must be positive');

  final K Function(T item) _keyOf;

  /// Page size used by the server.
  final int perPage;

  /// How [completeHead] merges when more than page 1 is loaded.
  final HeadMerge headMerge;

  List<T> _items = <T>[];
  List<T>? _snapshot;
  int _nextPage = 1;
  int _lastPage = 1;
  int? _total;
  bool _hasMore = false;
  bool _loadingMore = false;
  bool _refreshing = false;
  int _removed = 0;
  int _generation = 0;
  int _headSeq = 0;
  Object? _failure;
  PaginationFailureKind? _failureKind;

  /// Loaded rows in display order. Unmodifiable; a new list is created after
  /// every change, so it is safe to put in a Bloc state.
  List<T> get items => _snapshot ??= List<T>.unmodifiable(_items);

  /// Number of loaded rows.
  int get length => _items.length;

  /// Whether no row is loaded.
  bool get isEmpty => _items.isEmpty;

  /// Total rows on the server, or `null` when unknown. Reduced by
  /// [removeWhere], raised by [prepend].
  int? get total => _total;

  /// Last page number the server reported.
  int get lastPage => _lastPage;

  /// Whether the server may have more pages after the loaded ones.
  bool get hasMore => _hasMore;

  /// Whether a next-page request is in flight.
  bool get loadingMore => _loadingMore;

  /// Whether a head request is in flight.
  bool get refreshing => _refreshing;

  /// The last unhandled error, or `null`. While set, [beginNext] returns
  /// `null` unless called with `retry: true`.
  Object? get failure => _failure;

  /// Which request produced [failure], or `null` when there is none.
  PaginationFailureKind? get failureKind => _failureKind;

  /// Current generation. Bumped by [reset].
  int get generation => _generation;

  /// Drops every row and in-flight request and starts a new generation.
  /// Returns the new generation, to pass to [applyFirst].
  int reset() {
    _generation++;
    _items = <T>[];
    _snapshot = null;
    _nextPage = 1;
    _lastPage = 1;
    _total = null;
    _hasMore = false;
    _loadingMore = false;
    _refreshing = false;
    _removed = 0;
    _clearFailure();
    return _generation;
  }

  /// Sets the first page after [reset]. Returns `false` and changes nothing
  /// when [generation] is stale.
  bool applyFirst(int generation, Paged<T> page) {
    if (generation != _generation) return false;
    _replaceWith(page);
    return true;
  }

  /// Starts a next-page request. Returns `null` when a request is in flight,
  /// when there are no more pages, or when a failure is showing and [retry] is
  /// `false`. Otherwise it marks the request in flight, clears the failure if
  /// [retry] is `true`, and returns the ticket. Safe to call from a scroll
  /// listener many times.
  PageRequest? beginNext({bool retry = false}) {
    if (_loadingMore || !_hasMore) return null;
    if (_failure != null && !retry) return null;
    if (retry) _clearFailure();
    _loadingMore = true;
    return PageRequest._(_requestPage(), _generation, _removed);
  }

  /// Appends the rows of [page], skipping keys that are already loaded.
  /// Returns `false` and changes nothing when [request] is stale.
  bool completeNext(PageRequest request, Paged<T> page) {
    if (request.generation != _generation) return false;
    final known = {for (final item in _items) _keyOf(item)};
    final added = <T>[];
    for (final item in page.items) {
      if (known.add(_keyOf(item))) added.add(item);
    }
    if (added.isNotEmpty) _setItems([..._items, ...added]);
    _nextPage = request.page + 1;
    _lastPage = page.lastPage;
    _total = page.total ?? _total;
    _removed -= request._removedConsumed;
    if (_removed < 0) _removed = 0;
    // After the corrections, as beginNext would see them.
    _hasMore = page.items.isNotEmpty && _requestPage() <= _lastPage;
    _loadingMore = false;
    _clearFailure();
    return true;
  }

  /// Records a failed next-page request. Rows stay. Returns `false` when
  /// [request] is stale.
  bool failNext(PageRequest request, Object error) {
    if (request.generation != _generation) return false;
    _loadingMore = false;
    _failure = error;
    _failureKind = PaginationFailureKind.nextPage;
    return true;
  }

  /// Starts a head (page 1) request, for a realtime change or a refresh that
  /// keeps the loaded rows. Several may be in flight; only the last started
  /// is applied. With [retry] a refresh failure is cleared first.
  HeadRequest beginHead({bool retry = false}) {
    if (retry && _failureKind == PaginationFailureKind.refresh) {
      _clearFailure();
    }
    _refreshing = true;
    return HeadRequest._(_generation, ++_headSeq);
  }

  /// Applies a fresh page 1.
  ///
  /// With only page 1 loaded (or nothing loaded) the list is replaced exactly.
  /// Otherwise it is merged by [mode] (default [headMerge]); fresh rows win
  /// over loaded rows with the same key. Returns `false` and changes nothing
  /// when [request] is stale or not the last head request started.
  bool completeHead(HeadRequest request, Paged<T> fresh, {HeadMerge? mode}) {
    if (!_isCurrent(request)) return false;
    _refreshing = false;
    if (_nextPage <= 2) {
      // A page-2 request may be in flight. Keep its flag and its page number
      // (2) so no second request starts; completeNext appends with dedupe.
      _replaceWith(fresh, keepLoading: _loadingMore);
      return true;
    }
    final head = _dedupe(fresh.items);
    final headKeys = {for (final item in head) _keyOf(item)};
    final oldKeys = {for (final item in _items) _keyOf(item)};
    final anchored = (mode ?? headMerge) == HeadMerge.anchored;
    var from = 0;
    if (anchored) {
      from = _anchorIndex(head);
    }
    // Rows that left the list on the server shift later pages up. Count them
    // so the next request does not skip rows. Over-counting only re-fetches
    // rows that the dedupe drops. With no anchor (from == 0) the merge is a
    // union, so the union total rule applies.
    if (anchored && from > 0) {
      var dropped = 0;
      for (var i = 0; i < from; i++) {
        if (!headKeys.contains(_keyOf(_items[i]))) dropped++;
      }
      final inserted = headKeys.where((k) => !oldKeys.contains(k)).length;
      if (dropped > inserted) _removed += dropped - inserted;
    } else {
      final oldTotal = _total;
      final newTotal = fresh.total;
      if (oldTotal != null && newTotal != null && newTotal < oldTotal) {
        _removed += oldTotal - newTotal;
      }
    }
    final tail = <T>[
      for (var i = from; i < _items.length; i++)
        if (!headKeys.contains(_keyOf(_items[i]))) _items[i],
    ];
    _setItems([...head, ...tail]);
    _lastPage = fresh.lastPage;
    _total = fresh.total ?? _total;
    _hasMore = _requestPage() <= _lastPage;
    if (_failureKind == PaginationFailureKind.refresh) _clearFailure();
    return true;
  }

  /// Ends a head request silently: rows, failure and flags stay as they were
  /// except that the request is no longer in flight. Use for realtime merges.
  /// Returns `false` when [request] is stale.
  bool failHead(HeadRequest request) {
    if (!_isCurrent(request)) return false;
    _refreshing = false;
    return true;
  }

  /// Ends a head request with a visible [PaginationFailureKind.refresh]
  /// failure. Rows stay. Returns `false` when [request] is stale.
  bool failRefresh(HeadRequest request, Object error) {
    if (!_isCurrent(request)) return false;
    _refreshing = false;
    _failure = error;
    _failureKind = PaginationFailureKind.refresh;
    return true;
  }

  /// Removes loaded rows that match [test] and returns how many went.
  ///
  /// With [serverSide] `true` (default) the rows are gone on the server too,
  /// so later pages shift up and the next-page number is corrected. Pass
  /// `false` for rows that are only hidden locally.
  int removeWhere(bool Function(T item) test, {bool serverSide = true}) {
    final kept = <T>[];
    var count = 0;
    for (final item in _items) {
      if (test(item)) {
        count++;
      } else {
        kept.add(item);
      }
    }
    if (count == 0) return 0;
    _setItems(kept);
    if (serverSide) {
      _removed += count;
      final total = _total;
      if (total != null) _total = total >= count ? total - count : 0;
    }
    return count;
  }

  /// Puts [item] at the top. A row with the same key is moved there. For a
  /// row created by the user or pushed by realtime that the server will list
  /// first. The next page overlaps by one row, which the dedupe drops.
  void prepend(T item) {
    final key = _keyOf(item);
    final existed = _items.any((e) => _keyOf(e) == key);
    _setItems([item, ..._items.where((e) => _keyOf(e) != key)]);
    final total = _total;
    if (!existed && total != null) _total = total + 1;
  }

  /// Swaps the row with [key] for [item], in place. Returns `false` when no
  /// loaded row has that key.
  bool replace(K key, T item) {
    final index = _items.indexWhere((e) => _keyOf(e) == key);
    if (index < 0) return false;
    final next = [..._items];
    next[index] = item;
    _setItems(next);
    return true;
  }

  /// Replaces every row matching [test] with `patch(row)`, in place, and
  /// returns how many changed. [patch] must keep the row's key.
  int patchWhere(bool Function(T item) test, T Function(T item) patch) {
    var count = 0;
    final next = <T>[];
    for (final item in _items) {
      if (test(item)) {
        count++;
        next.add(patch(item));
      } else {
        next.add(item);
      }
    }
    if (count > 0) _setItems(next);
    return count;
  }

  /// Clears a showing failure so [beginNext] can run again without `retry`.
  void clearFailure() => _clearFailure();

  /// Page [beginNext] would ask for now: the next page number minus the pages
  /// that server-side removals pulled up. Never below 1.
  int _requestPage() {
    final page = _nextPage - (_removed + perPage - 1) ~/ perPage;
    return page < 1 ? 1 : page;
  }

  bool _isCurrent(HeadRequest r) =>
      r.generation == _generation && r._seq == _headSeq;

  /// Index in the old list from which old rows are kept as tail: just after
  /// the last fresh row that exists in the old list. Falls back to 0 (union)
  /// when none does.
  int _anchorIndex(List<T> head) {
    final indexByKey = <K, int>{
      for (var i = 0; i < _items.length; i++) _keyOf(_items[i]): i,
    };
    for (var i = head.length - 1; i >= 0; i--) {
      final at = indexByKey[_keyOf(head[i])];
      if (at != null) return at + 1;
    }
    return 0;
  }

  /// Replaces every row with [page]. With [keepLoading] a next-page request
  /// in flight stays in flight: the flag and [hasMore] are left as they are
  /// and the request's own completion sets them.
  void _replaceWith(Paged<T> page, {bool keepLoading = false}) {
    _setItems(_dedupe(page.items));
    _nextPage = page.currentPage + 1;
    _lastPage = page.lastPage;
    _total = page.total;
    if (!keepLoading) {
      _hasMore = page.items.isNotEmpty && page.currentPage < page.lastPage;
      _loadingMore = false;
    }
    _removed = 0;
    _clearFailure();
  }

  List<T> _dedupe(Iterable<T> rows) {
    final seen = <K>{};
    return [
      for (final row in rows)
        if (seen.add(_keyOf(row))) row,
    ];
  }

  void _setItems(List<T> next) {
    _items = next;
    _snapshot = null;
  }

  void _clearFailure() {
    _failure = null;
    _failureKind = null;
  }
}
