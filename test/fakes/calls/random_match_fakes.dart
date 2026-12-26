import 'dart:async';

import 'package:luvzy_app/modules/calls/domain/entities/call_record.dart';
import 'package:luvzy_app/modules/calls/domain/entities/random_match.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/confirm_random_match.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/find_random_match.dart';
import 'package:luvzy_app/modules/home/domain/entities/home_promo.dart';
import 'package:luvzy_app/modules/home/domain/usecases/get_home_promo.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/payments_info.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/wallet_summary.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_wallet_summary.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/watch_wallet_changes.dart';

/// A host as the server answers it. The key and token follow [n].
RandomMatchHost fakeHost(
  int n, {
  String keyPrefix = 'key',
  String tokenPrefix = 'tok',
}) => RandomMatchHost(
  profileKey: '$keyPrefix-$n',
  matchToken: '$tokenPrefix-$n',
  name: 'Host $n',
  age: 20 + n % 10,
  // No photo: widget tests would try to load a real URL.
  photoUrl: null,
  online: true,
  paidHost: true,
  billable: true,
  coinsPerMinute: 40,
);

RandomMatch fakeMatch(
  int n, {
  int balance = 100,
  CallType? type,
  List<String> orbit = const [],
}) => RandomMatch(
  host: fakeHost(n),
  type: type ?? CallType.video,
  orbitPhotos: orbit,
  balance: balance,
);

/// Scripted `POST /calls/random-match` in pick mode. Every request is
/// recorded; by default each answers a new host (`key-1`, `key-2`, ...).
class FakeFindRandomMatch implements FindRandomMatch {
  /// The `exclude` of every request, in order.
  final calls = <List<String>>[];

  /// Replaces the default answer. [n] is the request number, from 1.
  Future<RandomMatch> Function(int n, List<String> exclude)? handler;

  @override
  Future<RandomMatch> call({
    required CallType type,
    List<String> exclude = const [],
  }) {
    calls.add(List.of(exclude));
    final n = calls.length;
    return handler?.call(n, List.of(exclude)) ?? Future.value(fakeMatch(n));
  }
}

/// Scripted confirm mode. Records the tokens; by default answers the same
/// host with a fresh token (`conf-1`, `conf-2`, ...).
class FakeConfirmRandomMatch implements ConfirmRandomMatch {
  /// The `matchToken` of every request, in order.
  final tokens = <String>[];

  /// Replaces the default answer. [n] is the request number, from 1.
  Future<RandomMatch> Function(int n, String token)? handler;

  @override
  Future<RandomMatch> call({
    required CallType type,
    required String matchToken,
  }) {
    tokens.add(matchToken);
    final n = tokens.length;
    if (handler != null) return handler!(n, matchToken);
    final base = fakeHost(1);
    return Future.value(
      RandomMatch(
        type: type,
        balance: 100,
        host: RandomMatchHost(
          profileKey: 'conf-key-$n',
          matchToken: 'conf-$n',
          name: base.name,
          age: base.age,
          photoUrl: base.photoUrl,
          online: true,
          paidHost: true,
          billable: true,
          coinsPerMinute: 40,
        ),
      ),
    );
  }
}

class FakeGetHomePromo implements GetHomePromo {
  HomePromo result = const HomeNoPromo();
  Object? error;
  int reads = 0;

  @override
  bool get checkoutEnabled => true;

  @override
  Future<HomePromo> call({required bool girl}) async {
    reads++;
    final failure = error;
    if (failure != null) throw failure;
    return result;
  }
}

class FakeGetWalletSummary implements GetWalletSummary {
  int balance = 100;

  @override
  Future<WalletSummary> call() async => WalletSummary(
    balance: balance,
    payments: const PaymentsInfo(enabled: true),
  );
}

class FakeWatchWalletChanges implements WatchWalletChanges {
  final changes = StreamController<void>.broadcast();

  @override
  Stream<void> call() => changes.stream;
}
