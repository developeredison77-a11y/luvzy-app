import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/api/dio_api_client.dart' show clientPlatformName;
import '../../../../../core/errors/failure.dart';
import '../../../../home/domain/entities/home_promo.dart';
import '../../../../home/domain/usecases/get_home_promo.dart';
import '../../../../wallet/domain/entities/payments_info.dart';
import '../../../../wallet/domain/entities/play_checkout.dart';
import '../../../../wallet/domain/services/play_billing.dart';
import '../../../../wallet/domain/usecases/query_play_products.dart';
import '../../../../wallet/domain/usecases/get_wallet_summary.dart';
import '../../../../wallet/domain/usecases/watch_wallet_changes.dart';
import '../../../domain/entities/call_record.dart';
import '../../../domain/entities/random_match.dart';
import '../../../domain/usecases/confirm_random_match.dart';
import '../../../domain/usecases/find_random_match.dart';
import 'random_match_event.dart';
import 'random_match_state.dart';

/// The Random Call page: finds an online host, counts down, re-checks the
/// match and signals the page to place the call (`RandomMatchCallReady`).
/// Nothing is charged and no call exists until the page hands off.
///
/// Every search, shuffle, cancel, pause and retry starts a new generation:
/// answers and ticks of an older one are dropped.
class RandomMatchBloc extends Bloc<RandomMatchEvent, RandomMatchState> {
  RandomMatchBloc({
    required FindRandomMatch findMatch,
    required ConfirmRandomMatch confirmMatch,
    required GetHomePromo getPromo,
    required GetWalletSummary getWallet,
    required WatchWalletChanges watchWallet,
    QueryPlayProducts? queryPlayProducts,
    bool playSupported = true,
    String Function() platformName = clientPlatformName,
    this.type = CallType.video,
    this.countdownSeconds = 5,
    this.minSearch = const Duration(seconds: 2),
    this.minShuffle = const Duration(milliseconds: 1200),
  }) : _find = findMatch,
       _confirm = confirmMatch,
       _getPromo = getPromo,
       _getWallet = getWallet,
       _watchWallet = watchWallet,
       _queryPlayProducts = queryPlayProducts,
       _playSupported = playSupported,
       _platformName = platformName,
       super(const RandomMatchInitial()) {
    on<RandomMatchStarted>(_onStarted);
    on<RandomMatchCancelRequested>(_onCancel);
    on<RandomMatchShuffleRequested>(_onShuffle);
    on<RandomMatchRetryRequested>(_onRetry);
    on<RandomMatchForegroundChanged>(_onForeground);
    on<RandomMatchPurchaseStarted>(_onPurchaseStarted);
    on<RandomMatchPurchaseAbandoned>(_onPurchaseAbandoned);
    on<RandomMatchPurchaseCompleted>(_onPurchaseCompleted);
    on<RandomMatchReturnedFromWallet>(_onWalletReturn);
    on<RandomMatchWalletChanged>(_onWalletChanged);
    on<RandomMatchCallHandedOff>(_onHandedOff);
    on<RandomMatchCallStarted>((_, _) => _callStarted = true);
    on<RandomMatchCallFailed>(_onCallFailed);
    on<RandomMatchTicked>(_onTicked);
    on<RandomMatchPlayPricesRequested>((_, emit) => _loadPlayProducts(emit));
  }

  /// Most profile keys sent as exclusions (the server accepts 50).
  static const maxExclusions = 50;

  final CallType type;
  final int countdownSeconds;
  final Duration minSearch;
  final Duration minShuffle;

  final FindRandomMatch _find;
  final ConfirmRandomMatch _confirm;
  final GetHomePromo _getPromo;
  final GetWalletSummary _getWallet;
  final WatchWalletChanges _watchWallet;
  final QueryPlayProducts? _queryPlayProducts;

  /// False for a sideloaded Razorpay test build.
  final bool _playSupported;
  final String Function() _platformName;

  final _exclude = <String>[];
  final _waits = <Timer, Completer<void>>{};
  StreamSubscription<void>? _walletSub;
  Timer? _ticker;
  int _generation = 0;
  bool _foreground = true;
  bool _readyEmitted = false;

  /// The latest known coin balance. Every state carries it; a wallet change
  /// re-emits the current state with the new value.
  int? _balance;
  bool _callStarted = false;

  List<String> _orbit = const [];
  RandomMatchHost? _host;

  bool _stale(int generation) => isClosed || generation != _generation;

  Future<void> _wait(Duration duration) {
    final done = Completer<void>();
    late final Timer timer;
    timer = Timer(duration, () {
      _waits.remove(timer);
      if (!done.isCompleted) done.complete();
    });
    _waits[timer] = done;
    return done.future;
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }

  Future<int?> _tryBalance() async {
    try {
      final balance = (await _getWallet()).balance;
      _balance = balance;
      return balance;
    } on Object {
      return _balance;
    }
  }

  Future<void> _onStarted(
    RandomMatchStarted event,
    Emitter<RandomMatchState> emit,
  ) async {
    if (state is! RandomMatchInitial) return;
    _walletSub = _watchWallet().listen(
      (_) => add(const RandomMatchWalletChanged()),
      onError: (Object _) {},
    );
    final load = _tryBalance().then((_) {
      if (!isClosed && !emit.isDone) _emitBalance(emit);
      return _balance;
    });
    await _search(emit, shuffle: false, balanceLoad: load);
  }

  Future<void> _search(
    Emitter<RandomMatchState> emit, {
    required bool shuffle,
    Future<int?>? balanceLoad,
  }) async {
    final generation = ++_generation;
    _stopTicker();
    _readyEmitted = false;
    _callStarted = false;
    emit(
      shuffle
          ? RandomMatchShuffling(balance: _balance, orbitPhotos: _orbit)
          : RandomMatchSearching(balance: _balance, orbitPhotos: _orbit),
    );
    final minimum = _wait(shuffle ? minShuffle : minSearch);
    RandomMatch? match;
    Failure? failure;
    try {
      match = await _find(type: type, exclude: List.of(_exclude));
    } on Object catch (error) {
      failure = Failure.from(error);
    }
    await minimum;
    if (balanceLoad != null) await balanceLoad;
    if (_stale(generation)) return;
    if (failure != null || match == null) {
      await _emitFailure(
        failure ?? const Failure(FailureKind.unknown),
        generation,
        emit,
      );
      return;
    }
    final host = match.host;
    _balance = match.balance ?? _balance;
    if (match.orbitPhotos.isNotEmpty) _orbit = match.orbitPhotos;
    _exclude
      ..remove(host.profileKey)
      ..add(host.profileKey);
    while (_exclude.length > maxExclusions) {
      _exclude.removeAt(0);
    }
    _host = host;
    emit(RandomMatchFound(host, balance: _balance, orbitPhotos: _orbit));
    if (_foreground) {
      _startCountdown(emit, generation);
    } else {
      emit(_pausedCountdown(host));
    }
  }

  RandomMatchCountdown _pausedCountdown(RandomMatchHost host, [int? left]) =>
      RandomMatchCountdown(
        host,
        secondsLeft: left ?? countdownSeconds,
        paused: true,
        balance: _balance,
        orbitPhotos: _orbit,
      );

  void _startCountdown(Emitter<RandomMatchState> emit, int generation) {
    final host = _host;
    if (host == null) return;
    _stopTicker();
    emit(
      RandomMatchCountdown(
        host,
        secondsLeft: countdownSeconds,
        balance: _balance,
        orbitPhotos: _orbit,
      ),
    );
    _ticker = Timer.periodic(
      const Duration(seconds: 1),
      (_) => add(RandomMatchTicked(generation)),
    );
  }

  Future<void> _onTicked(
    RandomMatchTicked event,
    Emitter<RandomMatchState> emit,
  ) async {
    final current = state;
    if (event.generation != _generation ||
        current is! RandomMatchCountdown ||
        current.paused) {
      return;
    }
    final left = current.secondsLeft - 1;
    if (left > 0) {
      emit(
        RandomMatchCountdown(
          current.host,
          secondsLeft: left,
          balance: _balance,
          orbitPhotos: _orbit,
        ),
      );
      return;
    }
    _stopTicker();
    await _confirmMatch(emit, resume: false);
  }

  /// Re-checks the match. [resume] false: the countdown hit 0, so success
  /// hands the call off. True: the member came back, so success restarts the
  /// countdown.
  Future<void> _confirmMatch(
    Emitter<RandomMatchState> emit, {
    required bool resume,
  }) async {
    final host = _host;
    if (host == null) return;
    final generation = ++_generation;
    emit(RandomMatchConnecting(host, balance: _balance, orbitPhotos: _orbit));
    final RandomMatch fresh;
    try {
      fresh = await _confirm(type: type, matchToken: host.matchToken);
    } on Object catch (error) {
      if (_stale(generation)) return;
      await _emitFailure(Failure.from(error), generation, emit);
      return;
    }
    if (_stale(generation)) return;
    // The answer carries a fresh token; the next re-check needs it.
    _host = fresh.host;
    _balance = fresh.balance ?? _balance;
    if (!_foreground) {
      emit(_pausedCountdown(fresh.host));
    } else if (resume ||
        fresh.host.billable != host.billable ||
        fresh.host.coinsPerMinute != host.coinsPerMinute) {
      // Back from a pause, or the charge changed since the member saw it:
      // count down again, now showing the rate that will be charged.
      _startCountdown(emit, generation);
    } else if (!_readyEmitted) {
      _readyEmitted = true;
      emit(
        RandomMatchCallReady(
          fresh.host,
          balance: _balance,
          orbitPhotos: _orbit,
        ),
      );
    }
  }

  Future<void> _emitFailure(
    Failure failure,
    int generation,
    Emitter<RandomMatchState> emit,
  ) async {
    _balance = failure.balance ?? _balance;
    final code = failure.code;
    if (code == 'no_hosts_available') {
      emit(
        RandomMatchNoHosts(
          exhausted: failure.exhausted ?? false,
          balance: _balance,
          orbitPhotos: _orbit,
        ),
      );
    } else if (code == 'matched_host_unavailable') {
      emit(RandomMatchHostUnavailable(balance: _balance, orbitPhotos: _orbit));
    } else if (code == 'spending_paused') {
      emit(_failed(RandomMatchFailureKind.unavailable, failure));
    } else if (failure.statusCode == 422 && failure.requiredCoins != null) {
      await _emitInsufficient(failure, generation, emit);
    } else if (failure.isConnectionFailure) {
      emit(_failed(RandomMatchFailureKind.network, failure));
    } else if (failure.statusCode == 503 ||
        failure.kind == FailureKind.unavailable) {
      emit(_failed(RandomMatchFailureKind.unavailable, failure));
    } else if (failure.statusCode == 403 ||
        failure.kind == FailureKind.forbidden) {
      emit(_failed(RandomMatchFailureKind.forbidden, failure));
    } else {
      emit(_failed(RandomMatchFailureKind.other, failure));
    }
  }

  RandomMatchFailed _failed(RandomMatchFailureKind kind, Failure failure) =>
      RandomMatchFailed(
        kind,
        message: failure.serverMessage,
        balance: _balance,
        orbitPhotos: _orbit,
      );

  Future<void> _emitInsufficient(
    Failure failure,
    int generation,
    Emitter<RandomMatchState> emit,
  ) async {
    HomePromo? promo;
    try {
      promo = await _getPromo(girl: false);
    } on Object {
      promo = null;
    }
    if (_stale(generation)) return;
    final offered = promo is HomeCoinPacksPromo;
    final play =
        offered &&
        isPlayPurchase(
          platform: promo.platform ?? _platformName(),
          playSupported: _playSupported,
          playBilling: promo.playBilling,
        );
    final next = RandomMatchInsufficientCoins(
      requiredCoins: failure.requiredCoins ?? 0,
      packs: offered ? promo.packs : const [],
      checkoutOffered: offered,
      platform: offered ? promo.platform : null,
      testMode: offered && promo.testMode,
      playBilling: offered && promo.playBilling,
      alternativeBilling: offered && promo.alternativeBilling,
      play: play ? const PlayCheckout() : null,
      balance: _balance,
      orbitPhotos: _orbit,
    );
    emit(next);
    await _loadPlayProducts(emit);
  }

  /// Play's prices of the coins panel's packs, when Play sells them; none
  /// when Play cannot say.
  Future<void> _loadPlayProducts(Emitter<RandomMatchState> emit) async {
    final query = _queryPlayProducts;
    final asked = state;
    if (query == null ||
        asked is! RandomMatchCoinsState ||
        asked.play == null ||
        asked.packs.isEmpty) {
      return;
    }
    Map<String, PlayProduct> products;
    try {
      products = await query([
        for (final pack in asked.packs)
          if (pack.playProductId case final id? when id.isNotEmpty) id,
      ]);
    } on Exception {
      products = const {};
    }
    if (isClosed || emit.isDone) return;
    final current = state;
    // The panel may have closed, or show newer packs, meanwhile.
    if (current is! RandomMatchCoinsState || current.packs != asked.packs) {
      return;
    }
    final next = _withCoins(
      current,
      balance: current.balance,
      play: PlayCheckout(products),
    );
    if (next != current) emit(next);
  }

  RandomMatchCoinsState _withCoins(
    RandomMatchCoinsState s, {
    required int? balance,
    required PlayCheckout? play,
  }) => switch (s) {
    RandomMatchInsufficientCoins() => RandomMatchInsufficientCoins(
      requiredCoins: s.requiredCoins,
      packs: s.packs,
      checkoutOffered: s.checkoutOffered,
      platform: s.platform,
      testMode: s.testMode,
      playBilling: s.playBilling,
      alternativeBilling: s.alternativeBilling,
      play: play,
      balance: balance,
      orbitPhotos: s.orbitPhotos,
    ),
    RandomMatchPurchasing() => RandomMatchPurchasing(
      requiredCoins: s.requiredCoins,
      packs: s.packs,
      checkoutOffered: s.checkoutOffered,
      platform: s.platform,
      testMode: s.testMode,
      playBilling: s.playBilling,
      alternativeBilling: s.alternativeBilling,
      play: play,
      buyingId: s.buyingId,
      balance: balance,
      orbitPhotos: s.orbitPhotos,
    ),
  };

  void _onCancel(
    RandomMatchCancelRequested event,
    Emitter<RandomMatchState> emit,
  ) {
    final current = state;
    // Once the call is under way (or about to be) it is the call's to end.
    if (current is RandomMatchCallReady ||
        (current is RandomMatchCallInitiated && _callStarted) ||
        current is RandomMatchCancelled) {
      return;
    }
    _generation++;
    _stopTicker();
    emit(RandomMatchCancelled(balance: _balance, orbitPhotos: _orbit));
  }

  Future<void> _onShuffle(
    RandomMatchShuffleRequested event,
    Emitter<RandomMatchState> emit,
  ) async {
    final current = state;
    if (current is! RandomMatchFound && current is! RandomMatchCountdown) {
      return;
    }
    await _search(emit, shuffle: true);
  }

  Future<void> _onRetry(
    RandomMatchRetryRequested event,
    Emitter<RandomMatchState> emit,
  ) async {
    final current = state;
    if (current is RandomMatchNoHosts) {
      if (current.exhausted) _exclude.clear();
    } else if (current is! RandomMatchHostUnavailable &&
        current is! RandomMatchFailed) {
      return;
    }
    await _search(emit, shuffle: false);
  }

  Future<void> _onForeground(
    RandomMatchForegroundChanged event,
    Emitter<RandomMatchState> emit,
  ) async {
    if (_foreground == event.foreground) return;
    _foreground = event.foreground;
    final current = state;
    if (!_foreground) {
      if (current is RandomMatchCountdown && !current.paused) {
        _generation++;
        _stopTicker();
        emit(_pausedCountdown(current.host, current.secondsLeft));
      } else if (current is RandomMatchConnecting) {
        _generation++;
        emit(_pausedCountdown(current.host));
      }
    } else if (current is RandomMatchCountdown && current.paused) {
      await _confirmMatch(emit, resume: true);
    }
  }

  void _onPurchaseStarted(
    RandomMatchPurchaseStarted event,
    Emitter<RandomMatchState> emit,
  ) {
    final current = state;
    if (current is! RandomMatchCoinsState) return;
    emit(
      RandomMatchPurchasing(
        requiredCoins: current.requiredCoins,
        packs: current.packs,
        checkoutOffered: current.checkoutOffered,
        platform: current.platform,
        testMode: current.testMode,
        playBilling: current.playBilling,
        alternativeBilling: current.alternativeBilling,
        play: current.play,
        buyingId: event.packId,
        balance: _balance,
        orbitPhotos: _orbit,
      ),
    );
  }

  void _onPurchaseAbandoned(
    RandomMatchPurchaseAbandoned event,
    Emitter<RandomMatchState> emit,
  ) {
    final current = state;
    if (current is! RandomMatchPurchasing) return;
    emit(
      RandomMatchInsufficientCoins(
        requiredCoins: current.requiredCoins,
        packs: current.packs,
        checkoutOffered: current.checkoutOffered,
        platform: current.platform,
        testMode: current.testMode,
        playBilling: current.playBilling,
        alternativeBilling: current.alternativeBilling,
        play: current.play,
        balance: _balance,
        orbitPhotos: _orbit,
      ),
    );
  }

  Future<void> _onPurchaseCompleted(
    RandomMatchPurchaseCompleted event,
    Emitter<RandomMatchState> emit,
  ) async {
    if (!event.verified) return;
    if (state is! RandomMatchCoinsState) return;
    await _tryBalance();
    await _resumeIfFunded(emit, force: true);
  }

  Future<void> _onWalletReturn(
    RandomMatchReturnedFromWallet event,
    Emitter<RandomMatchState> emit,
  ) async {
    if (!_waitingForCoins) return;
    await _tryBalance();
    await _resumeIfFunded(emit);
  }

  Future<void> _onWalletChanged(
    RandomMatchWalletChanged event,
    Emitter<RandomMatchState> emit,
  ) async {
    // The call is being placed: nothing on screen depends on the balance.
    final current = state;
    if (current is RandomMatchCallReady ||
        current is RandomMatchCallInitiated) {
      return;
    }
    await _tryBalance();
    if (isClosed || emit.isDone) return;
    if (_waitingForCoins) {
      await _resumeIfFunded(emit);
    } else {
      _emitBalance(emit);
    }
  }

  bool get _waitingForCoins => state is RandomMatchCoinsState;

  Future<void> _resumeIfFunded(
    Emitter<RandomMatchState> emit, {
    bool force = false,
  }) async {
    // Another handler may have resumed the search while the balance loaded.
    if (isClosed || !_waitingForCoins) return;
    final current = state;
    final required = current is RandomMatchCoinsState
        ? current.requiredCoins
        : 0;
    final balance = _balance;
    if (force || (balance != null && balance >= required)) {
      await _search(emit, shuffle: false);
    } else {
      _emitBalance(emit);
    }
  }

  /// Emits the current state again with the latest [_balance] (the states
  /// are immutable; an equal state is not emitted twice).
  void _emitBalance(Emitter<RandomMatchState> emit) {
    if (isClosed || emit.isDone) return;
    final next = _withBalance(state, _balance);
    if (next != state) emit(next);
  }

  RandomMatchState _withBalance(RandomMatchState s, int? b) {
    final orbit = s.orbitPhotos;
    return switch (s) {
      RandomMatchInitial() => RandomMatchInitial(
        balance: b,
        orbitPhotos: orbit,
      ),
      RandomMatchSearching() => RandomMatchSearching(
        balance: b,
        orbitPhotos: orbit,
      ),
      RandomMatchShuffling() => RandomMatchShuffling(
        balance: b,
        orbitPhotos: orbit,
      ),
      RandomMatchFound() => RandomMatchFound(
        s.host,
        balance: b,
        orbitPhotos: orbit,
      ),
      RandomMatchCountdown() => RandomMatchCountdown(
        s.host,
        secondsLeft: s.secondsLeft,
        paused: s.paused,
        balance: b,
        orbitPhotos: orbit,
      ),
      RandomMatchConnecting() => RandomMatchConnecting(
        s.host,
        balance: b,
        orbitPhotos: orbit,
      ),
      RandomMatchCallReady() => RandomMatchCallReady(
        s.host,
        balance: b,
        orbitPhotos: orbit,
      ),
      RandomMatchCallInitiated() => RandomMatchCallInitiated(
        s.host,
        balance: b,
        orbitPhotos: orbit,
      ),
      RandomMatchInsufficientCoins() || RandomMatchPurchasing() => _withCoins(
        s as RandomMatchCoinsState,
        balance: b,
        play: s.play,
      ),
      RandomMatchNoHosts() => RandomMatchNoHosts(
        exhausted: s.exhausted,
        balance: b,
        orbitPhotos: orbit,
      ),
      RandomMatchHostUnavailable() => RandomMatchHostUnavailable(
        balance: b,
        orbitPhotos: orbit,
      ),
      RandomMatchFailed() => RandomMatchFailed(
        s.kind,
        message: s.message,
        balance: b,
        orbitPhotos: orbit,
      ),
      RandomMatchCancelled() => RandomMatchCancelled(
        balance: b,
        orbitPhotos: orbit,
      ),
    };
  }

  void _onHandedOff(
    RandomMatchCallHandedOff event,
    Emitter<RandomMatchState> emit,
  ) {
    final current = state;
    if (current is! RandomMatchCallReady) return;
    emit(
      RandomMatchCallInitiated(
        current.host,
        balance: _balance,
        orbitPhotos: _orbit,
      ),
    );
  }

  Future<void> _onCallFailed(
    RandomMatchCallFailed event,
    Emitter<RandomMatchState> emit,
  ) async {
    final current = state;
    if (current is! RandomMatchCallReady &&
        current is! RandomMatchCallInitiated) {
      return;
    }
    final required = event.requiredCoins;
    if (event.statusCode == 422 && required != null) {
      // The call could not be paid: the same coins panel as a search that
      // cannot be paid (the packs are read again).
      _balance = event.balance ?? _balance;
      await _emitInsufficient(
        Failure(
          FailureKind.validation,
          statusCode: 422,
          requiredCoins: required,
          balance: event.balance,
        ),
        ++_generation,
        emit,
      );
      return;
    }
    emit(
      event.statusCode == 409
          ? RandomMatchHostUnavailable(balance: _balance, orbitPhotos: _orbit)
          : RandomMatchFailed(
              RandomMatchFailureKind.other,
              balance: _balance,
              orbitPhotos: _orbit,
            ),
    );
  }

  @override
  Future<void> close() {
    _generation++;
    _stopTicker();
    for (final entry in _waits.entries) {
      entry.key.cancel();
      if (!entry.value.isCompleted) entry.value.complete();
    }
    _waits.clear();
    final sub = _walletSub;
    _walletSub = null;
    unawaited(sub?.cancel());
    return super.close();
  }
}
