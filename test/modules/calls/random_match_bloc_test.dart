// RandomMatchBloc: search, countdown, re-check, hand-off signal, coins and
// failure mapping. Time is faked; no widgets are involved.
import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_record.dart';
import 'package:luvzy_app/modules/calls/domain/entities/random_match.dart';
import 'package:luvzy_app/modules/calls/random/presentation/bloc/random_match_bloc.dart';
import 'package:luvzy_app/modules/calls/random/presentation/bloc/random_match_event.dart';
import 'package:luvzy_app/modules/calls/random/presentation/bloc/random_match_state.dart';
import 'package:luvzy_app/modules/home/domain/entities/home_promo.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/coin_package.dart';

import '../../fakes/calls/random_match_fakes.dart';

const _pack = CoinPackage(
  id: 1,
  code: 'STARTER',
  name: 'Starter',
  coins: 100,
  bonusCoins: 10,
  totalCoins: 110,
  priceMinor: 2000,
  currency: 'INR',
);

const _search = Duration(seconds: 2);
const _second = Duration(seconds: 1);

Failure _api(
  int status,
  FailureKind kind, {
  String? code,
  String? message,
  bool? exhausted,
  int? required,
  int? balance,
}) => Failure(
  kind,
  statusCode: status,
  code: code,
  serverMessage: message,
  exhausted: exhausted,
  requiredCoins: required,
  balance: balance,
);

class _Rig {
  _Rig(this.async) {
    bloc = RandomMatchBloc(
      findMatch: find,
      confirmMatch: confirm,
      getPromo: promo,
      getWallet: wallet,
      watchWallet: changes,
    );
    sub = bloc.stream.listen(states.add);
  }

  final FakeAsync async;
  final find = FakeFindRandomMatch();
  final confirm = FakeConfirmRandomMatch();
  final promo = FakeGetHomePromo();
  final wallet = FakeGetWalletSummary();
  final changes = FakeWatchWalletChanges();
  late final RandomMatchBloc bloc;
  late final StreamSubscription<RandomMatchState> sub;
  final states = <RandomMatchState>[];

  RandomMatchState get state => bloc.state;

  void add(RandomMatchEvent event) {
    bloc.add(event);
    async.flushMicrotasks();
  }

  void elapse(Duration duration) {
    async.elapse(duration);
    async.flushMicrotasks();
  }

  /// Start and run to the first countdown (5 seconds left).
  void toCountdown() {
    add(const RandomMatchStarted());
    elapse(_search);
  }

  /// Number of states of type [T] emitted so far.
  int count<T extends RandomMatchState>() => states.whereType<T>().length;

  void dispose() {
    unawaited(bloc.close());
    async.flushMicrotasks();
    unawaited(sub.cancel());
    unawaited(changes.changes.close());
    async.flushMicrotasks();
  }
}

void _scenario(String name, void Function(_Rig rig) body) {
  test(name, () {
    fakeAsync((async) {
      final rig = _Rig(async);
      body(rig);
      rig.dispose();
    });
  });
}

void main() {
  _scenario('search, found, countdown to 0, confirm, hand-off signal', (rig) {
    rig.find.handler = (n, e) => Future.value(
      fakeMatch(n, orbit: const ['https://cdn.luvzy.test/o/1.jpg']),
    );
    rig.add(const RandomMatchStarted());
    expect(rig.state, isA<RandomMatchSearching>());
    rig.elapse(_search);
    // The second Searching is the balance arriving.
    expect(rig.states.map((s) => s.runtimeType).toList(), [
      RandomMatchSearching,
      RandomMatchSearching,
      RandomMatchFound,
      RandomMatchCountdown,
    ]);
    final countdown = rig.state as RandomMatchCountdown;
    expect(countdown.secondsLeft, 5);
    expect(countdown.paused, isFalse);
    expect(countdown.host.profileKey, 'key-1');
    expect(countdown.orbitPhotos, isNotEmpty);
    expect(rig.state.balance, 100);
    expect(rig.find.calls, [<String>[]]);

    rig.elapse(_second * 4);
    expect((rig.state as RandomMatchCountdown).secondsLeft, 1);
    expect(rig.confirm.tokens, isEmpty);
    rig.elapse(_second);
    expect(rig.confirm.tokens, ['tok-1']);
    final ready = rig.state as RandomMatchCallReady;
    // The fresh answer's host is the one to call.
    expect(ready.host.profileKey, 'conf-key-1');
    expect(ready.host.coinsPerMinute, 40);
    expect(ready.balance, 100);
    expect(rig.count<RandomMatchConnecting>(), 1);

    rig.add(const RandomMatchCallHandedOff());
    expect(rig.state, isA<RandomMatchCallInitiated>());
    rig.add(const RandomMatchCallStarted());
    expect(rig.state, isA<RandomMatchCallInitiated>());
  });

  _scenario(
    'CallReady is emitted once, later ticks and events change nothing',
    (rig) {
      rig.toCountdown();
      rig.elapse(_second * 30);
      expect(rig.count<RandomMatchCallReady>(), 1);
      expect(rig.confirm.tokens, hasLength(1));
      rig.add(const RandomMatchShuffleRequested());
      rig.add(const RandomMatchRetryRequested());
      rig.add(const RandomMatchCancelRequested());
      rig.elapse(_second * 10);
      expect(rig.state, isA<RandomMatchCallReady>());
      expect(rig.count<RandomMatchCallReady>(), 1);
      expect(rig.find.calls, hasLength(1));
    },
  );

  _scenario('a late answer after Cancel emits nothing', (rig) {
    final late = Completer<RandomMatch>();
    rig.find.handler = (n, exclude) => late.future;
    rig.add(const RandomMatchStarted());
    rig.elapse(_search);
    rig.add(const RandomMatchCancelRequested());
    expect(rig.state, isA<RandomMatchCancelled>());
    final before = rig.states.length;
    late.complete(fakeMatch(1));
    rig.elapse(_second * 10);
    expect(rig.states.length, before);
    expect(rig.state, isA<RandomMatchCancelled>());
    // Cancel again: no new state.
    rig.add(const RandomMatchCancelRequested());
    expect(rig.states.length, before);
  });

  _scenario('Cancel during the countdown stops it', (rig) {
    rig.toCountdown();
    rig.elapse(_second * 2);
    rig.add(const RandomMatchCancelRequested());
    rig.elapse(_second * 20);
    expect(rig.state, isA<RandomMatchCancelled>());
    expect(rig.confirm.tokens, isEmpty);
  });

  _scenario('a double Shuffle sends one request with the previous key', (rig) {
    rig.toCountdown();
    rig.add(const RandomMatchShuffleRequested());
    rig.add(const RandomMatchShuffleRequested());
    expect(rig.state, isA<RandomMatchShuffling>());
    rig.elapse(const Duration(milliseconds: 1200));
    expect(rig.find.calls, hasLength(2));
    expect(rig.find.calls.last, ['key-1']);
    expect((rig.state as RandomMatchCountdown).host.profileKey, 'key-2');
    // The old countdown never confirms the first host.
    rig.elapse(_second * 5);
    expect(rig.confirm.tokens, ['tok-2']);
  });

  _scenario('Shuffle is ignored while searching', (rig) {
    rig.add(const RandomMatchStarted());
    rig.add(const RandomMatchShuffleRequested());
    expect(rig.state, isA<RandomMatchSearching>());
    rig.elapse(_search);
    expect(rig.find.calls, hasLength(1));
  });

  _scenario('background pauses, return re-checks and restarts from 5', (rig) {
    rig.toCountdown();
    rig.elapse(_second * 2);
    expect((rig.state as RandomMatchCountdown).secondsLeft, 3);

    rig.add(const RandomMatchForegroundChanged(false));
    final paused = rig.state as RandomMatchCountdown;
    expect(paused.paused, isTrue);
    expect(paused.secondsLeft, 3);
    rig.elapse(_second * 30);
    expect(rig.count<RandomMatchCallReady>(), 0);
    expect(rig.confirm.tokens, isEmpty);

    rig.add(const RandomMatchForegroundChanged(true));
    expect(rig.confirm.tokens, ['tok-1']);
    final restarted = rig.state as RandomMatchCountdown;
    expect(restarted.paused, isFalse);
    expect(restarted.secondsLeft, 5);
    // The token was refreshed by the first confirm.
    expect(restarted.host.matchToken, 'conf-1');

    rig.elapse(_second * 5);
    expect(rig.confirm.tokens, ['tok-1', 'conf-1']);
    expect(rig.state, isA<RandomMatchCallReady>());
    expect(rig.count<RandomMatchCallReady>(), 1);
  });

  _scenario('background while connecting drops the answer and pauses', (rig) {
    final gate = Completer<RandomMatch>();
    rig.toCountdown();
    rig.confirm.handler = (n, token) => gate.future;
    rig.elapse(_second * 5);
    expect(rig.state, isA<RandomMatchConnecting>());
    rig.add(const RandomMatchForegroundChanged(false));
    expect((rig.state as RandomMatchCountdown).paused, isTrue);
    gate.complete(fakeMatch(1));
    rig.elapse(_second);
    expect(rig.count<RandomMatchCallReady>(), 0);
    expect((rig.state as RandomMatchCountdown).paused, isTrue);
  });

  _scenario('a match found in the background waits paused', (rig) {
    rig.add(const RandomMatchStarted());
    rig.add(const RandomMatchForegroundChanged(false));
    rig.elapse(_search);
    expect((rig.state as RandomMatchCountdown).paused, isTrue);
    rig.elapse(_second * 20);
    expect(rig.confirm.tokens, isEmpty);
  });

  _scenario('the exclusion list is capped at 50, oldest dropped', (rig) {
    rig.toCountdown();
    for (var i = 0; i < 54; i++) {
      rig.add(const RandomMatchShuffleRequested());
      rig.elapse(const Duration(milliseconds: 1200));
    }
    expect(rig.find.calls, hasLength(55));
    final last = rig.find.calls.last;
    expect(last, hasLength(50));
    expect(last.first, 'key-5');
    expect(last.last, 'key-54');
    expect(last, isNot(contains('key-1')));
  });

  group('failures', () {
    void expectFailure(
      String name,
      Failure failure,
      void Function(_Rig rig) check,
    ) {
      _scenario(name, (rig) {
        rig.find.handler = (n, e) => Future.error(failure);
        rig.add(const RandomMatchStarted());
        rig.elapse(_search);
        check(rig);
      });
    }

    expectFailure(
      'no_hosts_available carries exhausted',
      _api(
        409,
        FailureKind.conflict,
        code: 'no_hosts_available',
        exhausted: true,
      ),
      (rig) => expect(
        rig.state,
        isA<RandomMatchNoHosts>().having((s) => s.exhausted, 'exhausted', true),
      ),
    );
    expectFailure(
      'no_hosts_available without exhausted',
      _api(409, FailureKind.conflict, code: 'no_hosts_available'),
      (rig) => expect(
        rig.state,
        isA<RandomMatchNoHosts>().having(
          (s) => s.exhausted,
          'exhausted',
          false,
        ),
      ),
    );
    expectFailure(
      'matched_host_unavailable',
      _api(409, FailureKind.conflict, code: 'matched_host_unavailable'),
      (rig) => expect(rig.state, isA<RandomMatchHostUnavailable>()),
    );
    expectFailure(
      'spending_paused carries the server message',
      _api(
        409,
        FailureKind.conflict,
        code: 'spending_paused',
        message: 'Calls are paused.',
      ),
      (rig) => expect(
        rig.state,
        isA<RandomMatchFailed>()
            .having((s) => s.kind, 'kind', RandomMatchFailureKind.unavailable)
            .having((s) => s.message, 'message', 'Calls are paused.'),
      ),
    );
    expectFailure(
      '503 is unavailable',
      _api(503, FailureKind.unavailable),
      (rig) => expect(
        (rig.state as RandomMatchFailed).kind,
        RandomMatchFailureKind.unavailable,
      ),
    );
    expectFailure(
      '403 is forbidden',
      _api(403, FailureKind.forbidden),
      (rig) => expect(
        (rig.state as RandomMatchFailed).kind,
        RandomMatchFailureKind.forbidden,
      ),
    );
    expectFailure(
      '429 is other',
      _api(429, FailureKind.rateLimited),
      (rig) => expect(
        (rig.state as RandomMatchFailed).kind,
        RandomMatchFailureKind.other,
      ),
    );
    expectFailure(
      'no connection is network',
      const Failure(FailureKind.network),
      (rig) => expect(
        (rig.state as RandomMatchFailed).kind,
        RandomMatchFailureKind.network,
      ),
    );
    expectFailure(
      'a 409 without a code is other, with its message',
      _api(409, FailureKind.conflict, message: 'You are already in a call.'),
      (rig) => expect(
        rig.state,
        isA<RandomMatchFailed>()
            .having((s) => s.kind, 'kind', RandomMatchFailureKind.other)
            .having((s) => s.message, 'message', 'You are already in a call.'),
      ),
    );
    expectFailure(
      'a 422 without required coins is other',
      _api(422, FailureKind.validation),
      (rig) => expect(
        (rig.state as RandomMatchFailed).kind,
        RandomMatchFailureKind.other,
      ),
    );

    _scenario('confirm: host gone gives HostUnavailable, Retry searches', (
      rig,
    ) {
      rig.toCountdown();
      rig.confirm.handler = (n, t) => Future.error(
        _api(409, FailureKind.conflict, code: 'matched_host_unavailable'),
      );
      rig.elapse(_second * 5);
      expect(rig.state, isA<RandomMatchHostUnavailable>());
      expect(rig.count<RandomMatchCallReady>(), 0);
      rig.add(const RandomMatchRetryRequested());
      rig.elapse(_search);
      expect(rig.find.calls, hasLength(2));
      // The host that went away stays excluded.
      expect(rig.find.calls.last, ['key-1']);
      expect(rig.state, isA<RandomMatchCountdown>());
    });

    _scenario('confirm: no connection gives Failed(network)', (rig) {
      rig.toCountdown();
      rig.confirm.handler = (n, t) =>
          Future.error(const Failure(FailureKind.network));
      rig.elapse(_second * 5);
      expect(
        (rig.state as RandomMatchFailed).kind,
        RandomMatchFailureKind.network,
      );
    });

    _scenario('Retry clears exclusions only after exhausted:true', (rig) {
      rig.toCountdown();
      // Second search: nobody left, not exhausted.
      rig.find.handler = (n, e) => n == 2
          ? Future.error(
              _api(
                409,
                FailureKind.conflict,
                code: 'no_hosts_available',
                exhausted: false,
              ),
            )
          : n == 3
          ? Future.error(
              _api(
                409,
                FailureKind.conflict,
                code: 'no_hosts_available',
                exhausted: true,
              ),
            )
          : Future.value(fakeMatch(n));
      rig.add(const RandomMatchShuffleRequested());
      rig.elapse(const Duration(milliseconds: 1200));
      expect((rig.state as RandomMatchNoHosts).exhausted, isFalse);
      rig.add(const RandomMatchRetryRequested());
      rig.elapse(_search);
      expect(rig.find.calls[2], ['key-1']);
      expect((rig.state as RandomMatchNoHosts).exhausted, isTrue);
      rig.add(const RandomMatchRetryRequested());
      rig.elapse(_search);
      expect(rig.find.calls[3], isEmpty);
      expect(rig.state, isA<RandomMatchCountdown>());
    });
  });

  group('coins', () {
    Failure insufficient({int required = 40, int balance = 10}) =>
        _api(422, FailureKind.validation, required: required, balance: balance);

    _scenario('422 offers Home packs', (rig) {
      rig.promo.result = const HomeCoinPacksPromo(
        [_pack],
        platform: 'android',
        testMode: true,
      );
      rig.find.handler = (n, e) => Future.error(insufficient());
      rig.add(const RandomMatchStarted());
      rig.elapse(_search);
      final state = rig.state as RandomMatchInsufficientCoins;
      expect(state.requiredCoins, 40);
      expect(state.balance, 10);
      expect(state.packs, [_pack]);
      expect(state.checkoutOffered, isTrue);
      expect(state.platform, 'android');
      expect(state.testMode, isTrue);
      expect(rig.promo.reads, 1);
    });

    _scenario('checkout locked: no packs, checkoutOffered false', (rig) {
      rig.promo.result = const HomeNoPromo();
      rig.find.handler = (n, e) => Future.error(insufficient());
      rig.add(const RandomMatchStarted());
      rig.elapse(_search);
      final state = rig.state as RandomMatchInsufficientCoins;
      expect(state.packs, isEmpty);
      expect(state.checkoutOffered, isFalse);
    });

    _scenario('a promo that fails to load reads as no checkout', (rig) {
      rig.promo.error = const Failure(FailureKind.network);
      rig.find.handler = (n, e) => Future.error(insufficient());
      rig.add(const RandomMatchStarted());
      rig.elapse(_search);
      expect(
        (rig.state as RandomMatchInsufficientCoins).checkoutOffered,
        isFalse,
      );
    });

    _scenario('confirm 422 gives InsufficientCoins', (rig) {
      rig.promo.result = const HomeCoinPacksPromo([_pack]);
      rig.toCountdown();
      rig.confirm.handler = (n, t) => Future.error(insufficient());
      rig.elapse(_second * 5);
      expect(rig.state, isA<RandomMatchInsufficientCoins>());
    });

    _scenario('a verified purchase searches again with the same exclusions', (
      rig,
    ) {
      rig.promo.result = const HomeCoinPacksPromo([_pack]);
      rig.toCountdown();
      rig.find.handler = (n, e) =>
          n == 2 ? Future.error(insufficient()) : Future.value(fakeMatch(n));
      rig.add(const RandomMatchShuffleRequested());
      rig.elapse(const Duration(milliseconds: 1200));
      expect(rig.state, isA<RandomMatchInsufficientCoins>());

      rig.add(const RandomMatchPurchaseStarted(1));
      expect(rig.state, isA<RandomMatchPurchasing>());
      final buying = rig.state as RandomMatchPurchasing;
      expect(buying.buyingId, 1);
      expect(buying.packs, [_pack]);
      expect(buying.checkoutOffered, isTrue);
      // A purchase still pending keeps the state.
      rig.add(const RandomMatchPurchaseCompleted(verified: false));
      rig.elapse(_second);
      expect(rig.state, isA<RandomMatchPurchasing>());
      expect(rig.find.calls, hasLength(2));

      rig.wallet.balance = 500;
      rig.add(const RandomMatchPurchaseCompleted(verified: true));
      expect(rig.state, isA<RandomMatchSearching>());
      expect(rig.state.balance, 500);
      rig.elapse(_search);
      expect(rig.find.calls, hasLength(3));
      expect(rig.find.calls.last, rig.find.calls[1]);
      expect(rig.find.calls.last, ['key-1']);
      expect(rig.state, isA<RandomMatchCountdown>());
    });

    _scenario('an abandoned purchase returns to the coins state', (rig) {
      rig.promo.result = const HomeCoinPacksPromo([_pack]);
      rig.find.handler = (n, e) => Future.error(insufficient());
      rig.add(const RandomMatchStarted());
      rig.elapse(_search);
      rig.add(const RandomMatchPurchaseStarted(1));
      rig.add(const RandomMatchPurchaseAbandoned());
      expect(rig.state, isA<RandomMatchInsufficientCoins>());
    });

    _scenario('returning from the wallet resumes only when funded', (rig) {
      rig.find.handler = (n, e) =>
          n == 1 ? Future.error(insufficient()) : Future.value(fakeMatch(n));
      rig.wallet.balance = 10;
      rig.add(const RandomMatchStarted());
      rig.elapse(_search);
      rig.add(const RandomMatchReturnedFromWallet());
      expect(rig.state, isA<RandomMatchInsufficientCoins>());
      expect(rig.find.calls, hasLength(1));

      rig.wallet.balance = 40;
      rig.add(const RandomMatchReturnedFromWallet());
      expect(rig.state, isA<RandomMatchSearching>());
      rig.elapse(_search);
      expect(rig.state, isA<RandomMatchCountdown>());
      expect(rig.find.calls, hasLength(2));
    });

    _scenario('a wallet change while waiting for coins resumes the search', (
      rig,
    ) {
      rig.find.handler = (n, e) =>
          n == 1 ? Future.error(insufficient()) : Future.value(fakeMatch(n));
      rig.wallet.balance = 10;
      rig.add(const RandomMatchStarted());
      rig.elapse(_search);
      rig.wallet.balance = 200;
      rig.changes.changes.add(null);
      rig.async.flushMicrotasks();
      expect(rig.state, isA<RandomMatchSearching>());
      rig.elapse(_search);
      expect(rig.find.calls, hasLength(2));
    });
  });

  group('after hand-off', () {
    _scenario('CallFailed 409 gives HostUnavailable', (rig) {
      rig.toCountdown();
      rig.elapse(_second * 5);
      rig.add(const RandomMatchCallHandedOff());
      rig.add(const RandomMatchCallFailed(statusCode: 409));
      expect(rig.state, isA<RandomMatchHostUnavailable>());
    });

    _scenario('another CallFailed gives Failed(other)', (rig) {
      rig.toCountdown();
      rig.elapse(_second * 5);
      rig.add(const RandomMatchCallFailed(statusCode: 500));
      expect(
        (rig.state as RandomMatchFailed).kind,
        RandomMatchFailureKind.other,
      );
    });

    _scenario('Cancel is refused once the call is ready or handed off', (rig) {
      rig.toCountdown();
      rig.elapse(_second * 5);
      rig.add(const RandomMatchCancelRequested());
      expect(rig.state, isA<RandomMatchCallReady>());
      rig.add(const RandomMatchCallHandedOff());
      rig.add(const RandomMatchCallStarted());
      rig.add(const RandomMatchCancelRequested());
      expect(rig.state, isA<RandomMatchCallInitiated>());
    });

    _scenario('Cancel works while the hand-off call has not been seen', (rig) {
      rig.toCountdown();
      rig.elapse(_second * 5);
      rig.add(const RandomMatchCallHandedOff());
      rig.add(const RandomMatchCancelRequested());
      expect(rig.state, isA<RandomMatchCancelled>());
    });

    _scenario('CallFailed 422 offers the packs like a search would', (rig) {
      rig.promo.result = const HomeCoinPacksPromo([_pack]);
      rig.toCountdown();
      rig.elapse(_second * 5);
      rig.add(const RandomMatchCallHandedOff());
      rig.add(
        const RandomMatchCallFailed(
          statusCode: 422,
          requiredCoins: 80,
          balance: 30,
        ),
      );
      rig.elapse(_second);
      final state = rig.state as RandomMatchInsufficientCoins;
      expect(state.requiredCoins, 80);
      expect(state.balance, 30);
      expect(state.packs, [_pack]);
    });

    _scenario('wallet changes after confirm do not fetch or change state', (
      rig,
    ) {
      rig.toCountdown();
      rig.elapse(_second * 5);
      rig.wallet.balance = 999;
      rig.changes.changes.add(null);
      rig.async.flushMicrotasks();
      expect(rig.state, isA<RandomMatchCallReady>());
      expect(rig.state.balance, 100);
      rig.add(const RandomMatchCallHandedOff());
      rig.changes.changes.add(null);
      rig.async.flushMicrotasks();
      expect(rig.state.balance, 100);
    });
  });

  _scenario('a wallet change keeps the countdown and shows the balance', (rig) {
    rig.toCountdown();
    rig.elapse(_second * 2);
    rig.wallet.balance = 250;
    rig.changes.changes.add(null);
    rig.async.flushMicrotasks();
    final countdown = rig.state as RandomMatchCountdown;
    expect(countdown.secondsLeft, 3);
    expect(countdown.balance, 250);
  });

  _scenario('a changed rate at confirm restarts the countdown, no call', (rig) {
    rig.toCountdown();
    final base = fakeHost(1);
    rig.confirm.handler = (n, t) => Future.value(
      RandomMatch(
        type: CallType.video,
        balance: 100,
        host: RandomMatchHost(
          profileKey: 'conf-key-$n',
          matchToken: 'conf-$n',
          name: base.name,
          age: base.age,
          photoUrl: null,
          online: true,
          paidHost: true,
          billable: true,
          coinsPerMinute: 90,
        ),
      ),
    );
    rig.elapse(_second * 5);
    expect(rig.state, isA<RandomMatchCountdown>());
    final countdown = rig.state as RandomMatchCountdown;
    expect(countdown.secondsLeft, 5);
    expect(countdown.host.coinsPerMinute, 90);
    expect(countdown.host.profileKey, 'conf-key-1');
    expect(rig.count<RandomMatchCallReady>(), 0);
  });

  test('close leaves no timers, mid-search and mid-countdown', () {
    fakeAsync((async) {
      final searching = _Rig(async);
      searching.add(const RandomMatchStarted());
      searching.dispose();
      expect(async.pendingTimers, isEmpty);

      final counting = _Rig(async);
      counting.toCountdown();
      counting.elapse(_second * 2);
      counting.dispose();
      expect(async.pendingTimers, isEmpty);
    });
  });
}
