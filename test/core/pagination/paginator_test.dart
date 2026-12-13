import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/pagination/paged.dart';
import 'package:luvzy_app/core/pagination/paginator.dart';

class _Row {
  const _Row(this.id, [this.label = '']);

  final int id;
  final String label;
}

class _Page implements Paged<_Row> {
  const _Page(this.items, this.currentPage, this.lastPage, this.total);

  @override
  final List<_Row> items;
  @override
  final int currentPage;
  @override
  final int lastPage;
  @override
  final int? total;
}

/// Server stand-in: an ordered id list cut into pages.
class _Server {
  _Server(Iterable<int> ids, {this.perPage = 20}) : ids = [...ids];

  final List<int> ids;
  final int perPage;

  _Page page(int n) {
    final last = ids.isEmpty ? 1 : (ids.length + perPage - 1) ~/ perPage;
    final start = (n - 1) * perPage;
    final rows = start >= ids.length
        ? <_Row>[]
        : ids.skip(start).take(perPage).map(_Row.new).toList();
    return _Page(rows, n, last, ids.length);
  }
}

Paginator<_Row, int> _make({
  int perPage = 20,
  HeadMerge merge = HeadMerge.anchored,
}) => Paginator<_Row, int>(
  keyOf: (r) => r.id,
  perPage: perPage,
  headMerge: merge,
);

List<int> _ids(Paginator<_Row, int> p) => p.items.map((r) => r.id).toList();

List<int> _range(int from, int to) => [for (var i = from; i <= to; i++) i];

/// Loads pages 1..[pages] from [server] into [p].
void _load(Paginator<_Row, int> p, _Server server, int pages) {
  p.applyFirst(p.reset(), server.page(1));
  for (var n = 2; n <= pages; n++) {
    final req = p.beginNext()!;
    p.completeNext(req, server.page(req.page));
  }
}

void main() {
  group('first page', () {
    test('applies rows, total and hasMore', () {
      final server = _Server(_range(1, 45));
      final p = _make();
      expect(p.hasMore, isFalse);
      expect(p.beginNext(), isNull);

      expect(p.applyFirst(p.reset(), server.page(1)), isTrue);

      expect(_ids(p), _range(1, 20));
      expect(p.total, 45);
      expect(p.hasMore, isTrue);
      expect(p.failure, isNull);
      expect(() => p.items.add(const _Row(99)), throwsUnsupportedError);
    });

    test('empty first page ends the list', () {
      final p = _make();
      p.applyFirst(p.reset(), _Server(const []).page(1));
      expect(p.isEmpty, isTrue);
      expect(p.hasMore, isFalse);
    });

    test('unknown total stays null', () {
      final p = _make();
      p.applyFirst(p.reset(), const _Page([_Row(1)], 1, 1, null));
      expect(p.total, isNull);
    });
  });

  group('append', () {
    test('appends in order and dedupes by key without replacing', () {
      final server = _Server(_range(1, 45));
      final p = _make();
      _load(p, server, 1);

      final req = p.beginNext()!;
      expect(req.page, 2);
      final dup = _Page(
        [const _Row(20, 'new'), ...server.page(2).items],
        2,
        3,
        45,
      );
      expect(p.completeNext(req, dup), isTrue);

      expect(_ids(p), _range(1, 40));
      expect(p.items.firstWhere((r) => r.id == 20).label, '');
      expect(p.loadingMore, isFalse);
    });

    test('snapshot is rebuilt after change and old snapshot is untouched', () {
      final server = _Server(_range(1, 45));
      final p = _make();
      _load(p, server, 1);
      final before = p.items;
      p.completeNext(p.beginNext()!, server.page(2));
      expect(before.length, 20);
      expect(p.items.length, 40);
    });
  });

  group('beginNext guard', () {
    test('returns null while a request is in flight', () {
      final p = _make();
      _load(p, _Server(_range(1, 100)), 1);
      final first = p.beginNext();
      expect(first, isNotNull);
      expect(p.loadingMore, isTrue);
      expect(p.beginNext(), isNull);
      expect(p.beginNext(retry: true), isNull);
    });
  });

  group('reset and stale responses', () {
    test('stale next-page response is dropped', () {
      final server = _Server(_range(1, 100));
      final p = _make();
      _load(p, server, 1);
      final req = p.beginNext()!;

      final gen = p.reset();
      expect(p.completeNext(req, server.page(2)), isFalse);
      expect(p.failNext(req, 'x'), isFalse);
      expect(p.isEmpty, isTrue);
      expect(p.failure, isNull);

      p.applyFirst(gen, server.page(1));
      expect(_ids(p), _range(1, 20));
      expect(p.loadingMore, isFalse);
    });

    test('stale first page and stale head response are dropped', () {
      final server = _Server(_range(1, 100));
      final p = _make();
      final oldGen = p.reset();
      final head = p.beginHead();
      final newGen = p.reset();

      expect(p.applyFirst(oldGen, server.page(1)), isFalse);
      expect(p.completeHead(head, server.page(1)), isFalse);
      expect(p.failHead(head), isFalse);
      expect(p.failRefresh(head, 'x'), isFalse);
      expect(p.isEmpty, isTrue);

      expect(p.applyFirst(newGen, server.page(1)), isTrue);
      expect(p.length, 20);
    });

    test('last started head request wins', () {
      final p = _make();
      _load(p, _Server(_range(1, 100)), 1);
      final first = p.beginHead();
      final second = p.beginHead();
      final older = _Server([7, 8, 9]);
      final newer = _Server([1, 2, 3]);

      expect(p.completeHead(first, older.page(1)), isFalse);
      expect(p.completeHead(second, newer.page(1)), isTrue);
      expect(_ids(p), [1, 2, 3]);
    });
  });

  group('end of list', () {
    test('no more requests after the last page', () {
      final server = _Server(_range(1, 45));
      final p = _make();
      _load(p, server, 3);
      expect(p.length, 45);
      expect(p.hasMore, isFalse);
      expect(p.beginNext(), isNull);
      expect(p.beginNext(retry: true), isNull);
    });

    test('an empty page ends the list even if lastPage says more', () {
      final p = _make();
      p.applyFirst(
        p.reset(),
        _Page([for (var i = 1; i <= 20; i++) _Row(i)], 1, 5, 100),
      );
      final req = p.beginNext()!;
      p.completeNext(req, const _Page([], 2, 5, 100));
      expect(p.hasMore, isFalse);
      expect(p.beginNext(), isNull);
    });
  });

  group('failure', () {
    test('next-page failure keeps rows, blocks scroll, retry appends', () {
      final server = _Server(_range(1, 45));
      final p = _make();
      _load(p, server, 1);

      final req = p.beginNext()!;
      expect(p.failNext(req, 'boom'), isTrue);

      expect(p.failure, 'boom');
      expect(p.failureKind, PaginationFailureKind.nextPage);
      expect(p.loadingMore, isFalse);
      expect(p.length, 20);
      expect(p.beginNext(), isNull);

      final retry = p.beginNext(retry: true)!;
      expect(retry.page, 2);
      expect(p.failure, isNull);
      p.completeNext(retry, server.page(2));
      expect(_ids(p), _range(1, 40));
      expect(p.failure, isNull);
    });

    test('refresh failure has its own kind and keeps rows', () {
      final server = _Server(_range(1, 45));
      final p = _make();
      _load(p, server, 2);

      final head = p.beginHead();
      expect(p.refreshing, isTrue);
      expect(p.failRefresh(head, 'offline'), isTrue);

      expect(p.refreshing, isFalse);
      expect(p.failureKind, PaginationFailureKind.refresh);
      expect(p.length, 40);
      expect(p.beginNext(), isNull);

      final retry = p.beginHead(retry: true);
      expect(p.failure, isNull);
      p.completeHead(retry, server.page(1));
      expect(p.failure, isNull);
    });

    test('silent head failure leaves state alone', () {
      final p = _make();
      _load(p, _Server(_range(1, 45)), 2);
      final head = p.beginHead();
      expect(p.failHead(head), isTrue);
      expect(p.failure, isNull);
      expect(p.refreshing, isFalse);
      expect(p.length, 40);
    });
  });

  group('removals', () {
    test('server-side removals do not skip rows on the next page', () {
      final server = _Server(_range(1, 100));
      final p = _make();
      _load(p, server, 2);

      // User blocks rows 1 and 2: gone locally and on the server.
      expect(p.removeWhere((r) => r.id <= 2), 2);
      server.ids.removeWhere((id) => id <= 2);
      expect(p.total, 98);

      final req = p.beginNext()!;
      expect(req.page, 2);
      p.completeNext(req, server.page(req.page));

      expect(_ids(p), _range(3, 42));
      final next = p.beginNext()!;
      expect(next.page, 3);
      p.completeNext(next, server.page(next.page));
      expect(_ids(p), _range(3, 62));
    });

    test('page number never drops below 1 and always advances', () {
      final server = _Server(_range(1, 100));
      final p = _make();
      _load(p, server, 2);
      p.removeWhere((r) => true);
      server.ids.clear();
      server.ids.addAll(_range(101, 160));

      final req = p.beginNext()!;
      expect(req.page, 1);
      p.completeNext(req, server.page(req.page));
      final after = p.beginNext()!;
      expect(after.page, 2);
    });

    test('local-only removal does not change the page number', () {
      final server = _Server(_range(1, 100));
      final p = _make();
      _load(p, server, 2);
      p.removeWhere((r) => r.id == 1, serverSide: false);
      expect(p.beginNext()!.page, 3);
    });

    test('failed request keeps the removal correction for the retry', () {
      final server = _Server(_range(1, 100));
      final p = _make();
      _load(p, server, 2);
      p.removeWhere((r) => r.id == 1);
      p.failNext(p.beginNext()!, 'x');
      expect(p.beginNext(retry: true)!.page, 2);
    });
  });

  group('head merge', () {
    test('only page 1 loaded replaces exactly', () {
      final p = _make();
      _load(p, _Server(_range(1, 45)), 1);
      final head = p.beginHead();
      p.completeHead(head, _Page(const [_Row(50), _Row(51)], 1, 1, 2));
      expect(_ids(p), [50, 51]);
      expect(p.hasMore, isFalse);
      expect(p.total, 2);
    });

    test('insert at top with tail loaded loses no row (anchored)', () {
      final server = _Server(_range(1, 60));
      final p = _make();
      _load(p, server, 2);

      server.ids.insertAll(0, [101, 102]);
      final head = p.beginHead();
      p.completeHead(head, server.page(1));

      expect(_ids(p), [101, 102, ..._range(1, 40)]);
      expect(p.total, 62);
      expect(p.hasMore, isTrue);

      // Next page: row 39/40 overlap is deduped, 41 is not skipped.
      final req = p.beginNext()!;
      p.completeNext(req, server.page(req.page));
      expect(_ids(p), [101, 102, ..._range(1, 58)]);
      expect(p.hasMore, isTrue);
    });

    test('head removal drops the rows and keeps the tail (anchored)', () {
      final server = _Server(_range(1, 60));
      final p = _make();
      _load(p, server, 2);

      server.ids.removeWhere((id) => id <= 3);
      p.completeHead(p.beginHead(), server.page(1));

      expect(_ids(p), _range(4, 40));

      // Ids 41-43 moved up into the skipped range; they must still load.
      final req = p.beginNext()!;
      p.completeNext(req, server.page(req.page));
      expect(_ids(p), _range(4, 43));
      expect(_ids(p).toSet(), hasLength(40));
    });

    test('anchored drops 3 then next pages load with no gap or dupes', () {
      final server = _Server(_range(1, 100));
      final p = _make();
      _load(p, server, 2);

      server.ids.removeWhere((id) => id <= 3);
      p.completeHead(p.beginHead(), server.page(1));
      expect(_ids(p), _range(4, 40));

      for (var i = 0; i < 2; i++) {
        final req = p.beginNext()!;
        p.completeNext(req, server.page(req.page));
      }
      expect(_ids(p), _range(4, 63));
      expect(_ids(p).toSet(), hasLength(_ids(p).length));
    });

    test('anchored 2 inserts and 2 drops keeps the next page request', () {
      final server = _Server(_range(1, 100));
      final p = _make();
      _load(p, server, 2);

      server.ids.removeWhere((id) => id <= 2);
      server.ids.insertAll(0, [101, 102]);
      p.completeHead(p.beginHead(), server.page(1));
      expect(_ids(p), [101, 102, ..._range(3, 40)]);

      final req = p.beginNext()!;
      expect(req.page, 3);
      p.completeNext(req, server.page(req.page));
      expect(_ids(p), [101, 102, ..._range(3, 60)]);
      expect(_ids(p).toSet(), hasLength(_ids(p).length));
    });

    test('union total shrink corrects the next page', () {
      final server = _Server(_range(1, 100));
      final p = _make(merge: HeadMerge.union);
      _load(p, server, 2);

      server.ids.remove(1);
      p.completeHead(p.beginHead(), server.page(1));
      expect(p.total, 99);

      final req = p.beginNext()!;
      expect(req.page, 2);
      p.completeNext(req, server.page(req.page));
      // Row 1 stays (union never removes); row 41 is not skipped.
      expect(_ids(p).toSet(), _range(1, 41).toSet());
      expect(_ids(p), hasLength(41));

      // A repeated head with the same total does not count again.
      p.completeHead(p.beginHead(), server.page(1));
      expect(p.beginNext()!.page, 3);
    });

    test('anchored deletion that lowers lastPage still loads the tail', () {
      final server = _Server(_range(1, 47));
      final p = _make();
      _load(p, server, 2);

      server.ids.removeWhere((id) => id <= 8);
      p.completeHead(p.beginHead(), server.page(1));
      expect(p.hasMore, isTrue);

      final req = p.beginNext()!;
      p.completeNext(req, server.page(req.page));
      expect(_ids(p), _range(9, 47));
      expect(_ids(p).toSet(), hasLength(39));
      expect(p.hasMore, isFalse);
    });

    test('union deletion that lowers lastPage still loads the tail', () {
      final server = _Server(_range(1, 47));
      final p = _make(merge: HeadMerge.union);
      _load(p, server, 2);

      server.ids.removeWhere((id) => id <= 8);
      p.completeHead(p.beginHead(), server.page(1));
      expect(p.hasMore, isTrue);

      final req = p.beginNext()!;
      p.completeNext(req, server.page(req.page));
      expect(_ids(p).toSet(), _range(1, 47).toSet());
      expect(_ids(p), hasLength(47));
    });

    test('anchored with every loaded row deleted leaves no gap', () {
      final server = _Server(_range(1, 100));
      final p = _make();
      _load(p, server, 2);

      server.ids.removeWhere((id) => id <= 40);
      p.completeHead(p.beginHead(), server.page(1));

      for (var req = p.beginNext(); req != null; req = p.beginNext()) {
        p.completeNext(req, server.page(req.page));
      }
      expect(_ids(p).toSet(), _range(1, 100).toSet());
      expect(_ids(p), hasLength(100));
    });

    test('head during an in-flight page 2 keeps the request single', () {
      final server = _Server(_range(1, 100));
      final p = _make();
      p.applyFirst(p.reset(), server.page(1));

      final req = p.beginNext()!;
      expect(req.page, 2);
      p.completeHead(p.beginHead(), server.page(1));

      expect(p.loadingMore, isTrue);
      expect(p.hasMore, isTrue);
      expect(p.beginNext(), isNull);
      expect(p.beginNext(retry: true), isNull);

      // A head that shrinks to one page must not end the list mid-flight.
      p.completeHead(p.beginHead(), _Page(server.page(1).items, 1, 1, 20));
      expect(p.loadingMore, isTrue);
      expect(p.hasMore, isTrue);
      expect(p.beginNext(), isNull);

      expect(p.completeNext(req, server.page(2)), isTrue);
      expect(_ids(p), _range(1, 40));
      expect(p.loadingMore, isFalse);
    });

    test('page 2 completes after a head, next request is page 3', () {
      final server = _Server(_range(1, 100));
      final p = _make();
      p.applyFirst(p.reset(), server.page(1));
      final req = p.beginNext()!;
      p.completeHead(p.beginHead(), server.page(1));
      p.completeNext(req, server.page(2));
      final next = p.beginNext()!;
      expect(next.page, 3);
    });

    test('fresh data wins on dedupe', () {
      final server = _Server(_range(1, 60));
      final p = _make();
      _load(p, server, 2);
      final fresh = server.page(1);
      p.completeHead(
        p.beginHead(),
        _Page([const _Row(1, 'online'), ...fresh.items.skip(1)], 1, 3, 60),
      );
      expect(p.items.first.label, 'online');
      expect(p.length, 40);
    });

    test('union moves a tail row to the top and keeps the rest', () {
      final server = _Server(_range(1, 60));
      final p = _make(merge: HeadMerge.union);
      _load(p, server, 2);

      // Row 35 (loaded tail) becomes first on the server.
      server.ids.remove(35);
      server.ids.insert(0, 35);
      p.completeHead(p.beginHead(), server.page(1));

      expect(_ids(p).first, 35);
      expect(_ids(p).where((id) => id == 35), hasLength(1));
      expect(p.length, 40);
      expect(_ids(p).toSet(), _range(1, 40).toSet());
    });

    test('anchored falls back to union when no fresh row is known', () {
      final server = _Server(_range(1, 60));
      final p = _make();
      _load(p, server, 2);
      final fresh = _Page([for (var i = 201; i <= 220; i++) _Row(i)], 1, 4, 80);
      p.completeHead(p.beginHead(), fresh);
      expect(p.length, 60);
      expect(_ids(p).take(20), _range(201, 220));
      expect(_ids(p).skip(20), _range(1, 40));
    });

    test('per-call mode overrides the default', () {
      final server = _Server(_range(1, 60));
      final p = _make();
      _load(p, server, 2);
      server.ids.removeWhere((id) => id <= 3);
      p.completeHead(p.beginHead(), server.page(1), mode: HeadMerge.union);
      expect(_ids(p), [..._range(4, 23), 1, 2, 3, ..._range(24, 40)]);
    });
  });

  group('prepend, replace, patch', () {
    test('prepend then next page dedupes the overlap', () {
      final server = _Server(_range(1, 60));
      final p = _make();
      _load(p, server, 1);

      p.prepend(const _Row(101));
      server.ids.insert(0, 101);
      expect(_ids(p).first, 101);
      expect(p.total, 61);

      final req = p.beginNext()!;
      p.completeNext(req, server.page(req.page));
      expect(_ids(p), [101, ..._range(1, 39)]);
    });

    test('prepend moves an existing row to the top without raising total', () {
      final p = _make();
      _load(p, _Server(_range(1, 10)), 1);
      p.prepend(const _Row(5, 'moved'));
      expect(_ids(p).take(3), [5, 1, 2]);
      expect(p.length, 10);
      expect(p.total, 10);
    });

    test('patchWhere updates matching rows in place', () {
      final p = _make();
      _load(p, _Server(_range(1, 10)), 1);
      final n = p.patchWhere((r) => r.id.isEven, (r) => _Row(r.id, 'online'));
      expect(n, 5);
      expect(_ids(p), _range(1, 10));
      expect(p.items[1].label, 'online');
      expect(p.items[0].label, '');
      expect(p.patchWhere((r) => r.id > 100, (r) => r), 0);
    });

    test('replace swaps one row in place', () {
      final p = _make();
      _load(p, _Server(_range(1, 5)), 1);
      expect(p.replace(3, const _Row(3, 'x')), isTrue);
      expect(p.items[2].label, 'x');
      expect(p.replace(99, const _Row(99)), isFalse);
    });
  });

  test('240 items over 10 pages load without duplicates', () {
    final server = _Server(_range(1, 240), perPage: 24);
    final p = _make(perPage: 24);
    p.applyFirst(p.reset(), server.page(1));
    var requests = 1;
    for (var req = p.beginNext(); req != null; req = p.beginNext()) {
      p.completeNext(req, server.page(req.page));
      requests++;
    }
    expect(requests, 10);
    expect(p.length, 240);
    expect(_ids(p).toSet(), hasLength(240));
    expect(_ids(p), _range(1, 240));
    expect(p.hasMore, isFalse);
  });
}
