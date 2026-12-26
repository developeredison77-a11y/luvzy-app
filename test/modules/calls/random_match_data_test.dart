// Random Call matchmaking data layer: request body, parsing, error mapping.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/api/api_support.dart';
import 'package:luvzy_app/core/api/session_signal.dart';
import 'package:luvzy_app/core/config/app_env.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/core/realtime/realtime_hub.dart';
import 'package:luvzy_app/modules/calls/data/datasources/call_remote_data_source.dart';
import 'package:luvzy_app/modules/calls/data/repositories/call_repository_impl.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_record.dart';
import 'package:luvzy_app/modules/calls/domain/entities/random_match.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/confirm_random_match.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/find_random_match.dart';

import '../../fakes/calls/call_fakes.dart';
import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/core/fake_reverb_client.dart';

const _body = {
  'data': {
    'match': {
      'profile_key': 'key-1',
      'match_token': 'token-1',
      'name': 'Ananya',
      'age': 24,
      'photo': 'https://cdn.luvzy.test/p/1.jpg',
      'presence': 'online',
      'is_paid_host': true,
      'billable': true,
      'coins_per_minute': 40,
    },
    'orbit': [
      {'photo': 'https://cdn.luvzy.test/p/2.jpg'},
      {'photo': null},
      {'photo': 'https://cdn.luvzy.test/p/3.jpg'},
    ],
    'balance': 120,
    'type': 'video',
  },
};

Future<Failure> _failure(Future<Object?> future) async {
  try {
    await future;
  } on Failure catch (failure) {
    return failure;
  }
  fail('expected a Failure');
}

void main() {
  late GatedHttpAdapter api;
  late StreamController<SessionSignal> signals;
  late RealtimeHub hub;
  late CallRepositoryImpl repository;

  setUp(() {
    ApiSupport.configure(const AppEnv(apiBaseUrl: testApiBase));
    api = GatedHttpAdapter();
    signals = StreamController<SessionSignal>.broadcast();
    hub = RealtimeHub(
      client: FakeReverbClient(),
      sessionSignals: signals.stream,
    );
    repository = CallRepositoryImpl(
      remote: CallRemoteDataSource(testClient(api)),
      realtime: hub,
    )..updateSession('boy');
  });

  tearDown(() async {
    await hub.dispose();
    await repository.dispose();
    await signals.close();
  });

  test('search posts type and exclusions and parses the match', () async {
    api.reply('POST', '/calls/random-match', 200, _body);
    final match = await FindRandomMatch(
      repository,
    ).call(type: CallType.video, exclude: const ['a', 'b']);
    final sent = api.sent('POST', '/calls/random-match').single.json;
    expect(sent['type'], 'video');
    expect(sent['exclude'], ['a', 'b']);
    expect(sent.containsKey('match_token'), isFalse);
    expect(sent.containsKey('profile_key'), isFalse);
    expect(
      match,
      const RandomMatch(
        type: CallType.video,
        host: RandomMatchHost(
          profileKey: 'key-1',
          matchToken: 'token-1',
          name: 'Ananya',
          age: 24,
          photoUrl: 'https://cdn.luvzy.test/p/1.jpg',
          online: true,
          paidHost: true,
          billable: true,
          coinsPerMinute: 40,
        ),
        orbitPhotos: [
          'https://cdn.luvzy.test/p/2.jpg',
          'https://cdn.luvzy.test/p/3.jpg',
        ],
        balance: 120,
      ),
    );
  });

  test('confirm posts the type and the match token', () async {
    api.reply('POST', '/calls/random-match', 200, _body);
    await ConfirmRandomMatch(
      repository,
    ).call(type: CallType.audio, matchToken: 'token-1');
    final sent = api.sent('POST', '/calls/random-match').single.json;
    expect(sent['type'], 'audio');
    expect(sent['match_token'], 'token-1');
    expect(sent.containsKey('profile_key'), isFalse);
  });

  test('errors keep code, required coins, balance and exhausted', () async {
    final find = FindRandomMatch(repository);

    api.reply('POST', '/calls/random-match', 422, {
      'message': 'Not enough coins.',
      'errors': {
        'coins': ['Not enough coins'],
      },
      'required_coins': 40,
      'balance': 10,
    });
    var failure = await _failure(find.call(type: CallType.video));
    expect(failure.statusCode, 422);
    expect(failure.requiredCoins, 40);
    expect(failure.balance, 10);

    api.reply('POST', '/calls/random-match', 409, {
      'message': 'No one is online.',
      'code': 'no_hosts_available',
      'exhausted': true,
    });
    failure = await _failure(find.call(type: CallType.video));
    expect(failure.kind, FailureKind.conflict);
    expect(failure.code, 'no_hosts_available');
    expect(failure.exhausted, isTrue);

    api.reply('POST', '/calls/random-match', 409, {
      'message': 'Gone.',
      'code': 'matched_host_unavailable',
    });
    failure = await _failure(find.call(type: CallType.video));
    expect(failure.code, 'matched_host_unavailable');
    expect(failure.exhausted, isNull);

    api.reply('POST', '/calls/random-match', 429, {'message': 'Slow down.'});
    failure = await _failure(find.call(type: CallType.video));
    expect(failure.kind, FailureKind.rateLimited);
  });
}
