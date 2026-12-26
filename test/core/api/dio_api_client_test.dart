import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/api/api_exception.dart';
import 'package:luvzy_app/core/api/api_logger.dart';
import 'package:luvzy_app/core/api/api_upload.dart';
import 'package:luvzy_app/core/api/dio_api_client.dart';
import 'package:luvzy_app/core/api/session_signal.dart';
import 'package:luvzy_app/core/config/app_env.dart';
import 'package:luvzy_app/core/errors/failure.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/core/memory_token_store.dart';

TypeMatcher<ApiException> _apiError(
  ApiErrorKind kind, {
  int? status,
  String? message,
}) {
  var matcher = isA<ApiException>().having((e) => e.kind, 'kind', kind);
  if (status != null) {
    matcher = matcher.having((e) => e.statusCode, 'status', status);
  }
  if (message != null) {
    matcher = matcher.having((e) => e.serverMessage, 'message', message);
  }
  return matcher;
}

void main() {
  late FakeHttpAdapter adapter;
  late MemoryTokenStore tokens;
  late DioApiClient api;

  setUp(() {
    adapter = FakeHttpAdapter();
    tokens = MemoryTokenStore('abc123');
    api = testClient(adapter, tokens: tokens);
  });

  tearDown(() => api.dispose());

  test(
    'GET sends bearer token, JSON accept header and encoded query',
    () async {
      adapter.reply('GET', '/wallet/transactions', 200, {'data': []});
      await api.get('/wallet/transactions', query: {'page': 2, 'per_page': 20});
      final request = adapter.requests.single;
      expect(request.method, 'GET');
      expect(
        request.uri.toString(),
        'https://api.test/api/mobile/v1/wallet/transactions?page=2&per_page=20',
      );
      expect(request.headers['authorization'], 'Bearer abc123');
      expect(request.headers['accept'], 'application/json');
      expect(request.body, isNull);
      expect(request.timeout, const Duration(seconds: 20));
    },
  );

  test('requests carry X-Client-Platform: android, ios on iOS', () async {
    adapter.reply('GET', '/wallet', 200, {'data': {}});
    await api.get('/wallet');
    expect(adapter.requests.last.headers['x-client-platform'], 'android');
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await api.get('/wallet');
    expect(adapter.requests.last.headers['x-client-platform'], 'ios');
  });

  test('POST and PATCH send JSON bodies with a JSON content type', () async {
    adapter
      ..reply('POST', '/calls', 201, {'data': {}})
      ..reply('PATCH', '/notification-preferences', 200, {});
    await api.post('/calls', body: {'type': 'video', 'random': true});
    await api.patch('/notification-preferences', body: {'a': 1});
    final post = adapter.requests.first;
    expect(post.headers['content-type'], contains('application/json'));
    expect(post.json, {'type': 'video', 'random': true});
    expect(adapter.requests.last.method, 'PATCH');
    expect(adapter.requests.last.json, {'a': 1});
  });

  test('unauthenticated calls do not reach the network', () async {
    tokens.token = null;
    final signals = <SessionSignal>[];
    final subscription = api.sessionSignals.listen(signals.add);
    addTearDown(subscription.cancel);
    await expectLater(
      api.get('/wallet'),
      throwsA(
        _apiError(
          ApiErrorKind.unauthenticated,
          status: 401,
        ).having((e) => e.code, 'code', ApiException.tokenMissingCode),
      ),
    );
    expect(adapter.requests, isEmpty);
    await Future<void>.delayed(Duration.zero);
    expect(signals, isEmpty, reason: 'no token means no expiry signal');
  });

  test('422 exposes the message and per-field errors', () async {
    adapter.reply('POST', '/wallet/orders', 422, {
      'message': 'The package id field is invalid.',
      'errors': {
        'package_id': ['The selected package id is invalid.'],
      },
    });
    try {
      await api.post('/wallet/orders', body: {'package_id': 9});
      fail('should throw');
    } on ApiException catch (error) {
      expect(error.kind, ApiErrorKind.validation);
      expect(error.statusCode, 422);
      expect(error.serverMessage, 'The package id field is invalid.');
      expect(error.fieldErrors['package_id'], [
        'The selected package id is invalid.',
      ]);
      expect(error.isConnectionFailure, isFalse);
      final failure = error.toFailure();
      expect(failure.kind, FailureKind.validation);
      expect(
        failure.fieldError('package_id'),
        'The selected package id is invalid.',
      );
    }
  });

  test('422 keeps extra fields such as required_coins and balance', () async {
    adapter.reply('POST', '/calls', 422, {
      'message': 'Not enough coins to start this call.',
      'errors': {
        'coins': ['Not enough coins'],
      },
      'required_coins': 40,
      'balance': 10,
    });
    try {
      await api.post('/calls', body: {});
      fail('should throw');
    } on ApiException catch (error) {
      expect(error.requiredCoins, 40);
      expect(error.balance, 10);
      expect(error.data['required_coins'], 40);
      expect(error.toFailure().requiredCoins, 40);
      expect(error.toFailure().balance, 10);
    }
  });

  test('409 and 503 surface the server message', () async {
    adapter
      ..reply('POST', '/calls', 409, {'message': 'Ananya is busy right now.'})
      ..reply('POST', '/wallet/orders', 503, {'message': 'Payments are off.'});
    await expectLater(
      api.post('/calls'),
      throwsA(
        _apiError(
          ApiErrorKind.conflict,
          status: 409,
          message: 'Ananya is busy right now.',
        ),
      ),
    );
    await expectLater(
      api.post('/wallet/orders'),
      throwsA(
        _apiError(
          ApiErrorKind.unavailable,
          status: 503,
          message: 'Payments are off.',
        ),
      ),
    );
  });

  test(
    '401 on an authenticated request clears the token and notifies',
    () async {
      adapter.reply('GET', '/auth/me', 401, {
        'message': 'Unauthenticated.',
        'code': 'token_revoked',
      });
      final notified = expectLater(
        api.sessionSignals,
        emits(
          const SessionExpired(
            code: 'token_revoked',
            serverMessage: 'Unauthenticated.',
          ),
        ),
      );
      await expectLater(
        api.get('/auth/me'),
        throwsA(_apiError(ApiErrorKind.unauthenticated, status: 401)),
      );
      await notified;
      expect(tokens.token, isNull);
    },
  );

  test('a pushed session end clears the token and notifies once', () async {
    final notified = expectLater(
      api.sessionSignals,
      emitsInOrder([
        const SessionExpired(
          code: 'account_inactive',
          serverMessage: 'Your account is not active.',
        ),
      ]),
    );
    await api.expireSession(
      code: 'account_inactive',
      message: 'Your account is not active.',
    );
    await api.expireSession(code: 'account_inactive');
    await notified;
    expect(tokens.token, isNull);
  });

  test('non-JSON error pages fall back to a kind without a message', () async {
    adapter.on(
      'GET',
      '/wallet',
      (_) => const FakeResponse(502, '<html>Bad gateway</html>'),
    );
    await expectLater(
      api.get('/wallet'),
      throwsA(_apiError(ApiErrorKind.unavailable, status: 502)),
    );
  });

  test('empty success bodies decode to an empty map', () async {
    adapter.on('POST', '/calls/1/end', (_) => const FakeResponse(204));
    expect(await api.post('/calls/1/end'), isEmpty);
  });

  test('transport failures become network and timeout kinds', () async {
    adapter
      ..on('GET', '/a', (_) => throw const SocketException('down'))
      ..on('GET', '/b', (_) => throw TimeoutException('slow'));
    await expectLater(
      api.get('/a'),
      throwsA(
        _apiError(
          ApiErrorKind.network,
        ).having((e) => e.isConnectionFailure, 'connection', isTrue),
      ),
    );
    await expectLater(api.get('/b'), throwsA(_apiError(ApiErrorKind.timeout)));
  });

  test(
    'unauthenticated requests carry no bearer; saveToken stores the token',
    () async {
      tokens.token = null;
      adapter.reply('POST', '/auth/otp/verify', 200, {
        'token': 'new-token',
        'user': {'id': 3},
      });
      final response = await api.post(
        '/auth/otp/verify',
        body: {'phone': '+919999999999', 'challenge_id': 'c', 'otp': '123456'},
        auth: false,
      );
      expect(
        adapter.requests.single.headers.containsKey('authorization'),
        isFalse,
      );
      expect(tokens.token, isNull, reason: 'the client never stores by itself');
      await api.saveToken(response['token']! as String);
      expect(tokens.token, 'new-token');
      expect(await api.hasToken(), isTrue);
      expect(await api.authHeaders(), {'authorization': 'Bearer new-token'});
    },
  );

  test(
    'PUT and DELETE use their verbs; list query values repeat the key',
    () async {
      adapter
        ..reply('PUT', '/home/interactions/7', 200, {'active': true})
        ..reply('DELETE', '/home/stories/3', 200, {'message': 'Story deleted.'})
        ..reply('GET', '/home/explore', 200, {'data': []});
      await api.put(
        '/home/interactions/7',
        body: {'type': 'like', 'active': true},
      );
      await api.delete('/home/stories/3');
      await api.get(
        '/home/explore',
        query: {
          'actions[]': ['video', 'chat'],
          'q': null,
          'page': 1,
        },
      );
      expect(adapter.requests[0].method, 'PUT');
      expect(adapter.requests[0].json, {'type': 'like', 'active': true});
      expect(adapter.requests[1].method, 'DELETE');
      expect(adapter.requests[1].body, isNull);
      expect(adapter.requests[1].headers.containsKey('content-type'), isFalse);
      final query = adapter.requests[2].uri.queryParametersAll;
      expect(query['actions[]'], ['video', 'chat']);
      expect(query['page'], ['1']);
      expect(query.containsKey('q'), isFalse);
    },
  );

  test('postMultipart carries uploads, fields and the bearer token', () async {
    adapter.reply('POST', '/home/profile/photo', 202, {'status': 'pending'});
    final response = await api.postMultipart(
      '/home/profile/photo',
      uploads: [
        ApiUpload.bytes(
          field: 'profile_image',
          filename: 'me.jpg',
          contentType: 'image/jpeg',
          bytes: [1, 2, 3],
        ),
      ],
      fields: {'note': 'hi'},
      timeout: const Duration(minutes: 2),
    );
    final request = adapter.requests.single;
    expect(response['status'], 'pending');
    expect(request.headers['authorization'], 'Bearer abc123');
    expect(
      request.headers['content-type'],
      startsWith('multipart/form-data; boundary=luvzy-'),
    );
    expect(request.form!.fields.single.key, 'note');
    expect(request.form!.fields.single.value, 'hi');
    expect(request.form!.files.single.key, 'profile_image');
    expect(request.form!.files.single.value.filename, 'me.jpg');
    expect(request.form!.files.single.value.length, 3);
    expect(request.timeout, const Duration(minutes: 2));
  });

  test('the real transport writes a well-formed multipart body', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    late String contentType;
    late int contentLength;
    late String? authorization;
    final received = <int>[];
    server.listen((request) async {
      contentType = request.headers.contentType.toString();
      contentLength = request.contentLength;
      authorization = request.headers.value('authorization');
      await for (final chunk in request) {
        received.addAll(chunk);
      }
      request.response
        ..statusCode = 201
        ..headers.contentType = ContentType.json
        ..write('{"ok":true}');
      await request.response.close();
    });
    final real = DioApiClient(
      tokenStore: MemoryTokenStore('abc123'),
      env: AppEnv(apiBaseUrl: 'http://127.0.0.1:${server.port}'),
      requireHttps: false,
    );
    addTearDown(real.dispose);
    final response = await real.postMultipart(
      '/home/stories',
      fields: {'caption': 'Sunset'},
      uploads: [
        ApiUpload.bytes(
          field: 'media',
          filename: 'a"b.jpg',
          contentType: 'image/jpeg',
          bytes: [0, 1, 2, 255],
        ),
      ],
    );
    expect(response['ok'], true);
    expect(authorization, 'Bearer abc123');
    expect(contentType, startsWith('multipart/form-data; boundary=luvzy-'));
    expect(contentLength, received.length);
    final boundary = RegExp(
      'boundary=(.+)\$',
    ).firstMatch(contentType)!.group(1)!;
    final text = latin1.decode(received);
    expect(text, startsWith('--$boundary\r\n'));
    expect(text, endsWith('--$boundary--\r\n'));
    expect(
      text,
      contains(
        'Content-Disposition: form-data; name="caption"\r\n\r\nSunset\r\n',
      ),
    );
    expect(
      text.toLowerCase(),
      contains(
        'content-disposition: form-data; name="media"; filename="ab.jpg"\r\n'
        'content-type: image/jpeg\r\n\r\n',
      ),
    );
    final payloadAt =
        text.indexOf('image/jpeg\r\n\r\n') + 'image/jpeg\r\n\r\n'.length;
    expect(received.sublist(payloadAt, payloadAt + 4), [0, 1, 2, 255]);
  });

  group('new behaviour', () {
    test(
      'concurrent 401s report one expiry until a new token is saved',
      () async {
        adapter.reply('GET', '/wallet', 401, {'message': 'Unauthenticated.'});
        final signals = <SessionSignal>[];
        final subscription = api.sessionSignals.listen(signals.add);
        addTearDown(subscription.cancel);
        tokens.token = 'abc123';
        await Future.wait([
          api.get('/wallet').then((_) {}, onError: (_) {}),
          api.get('/wallet').then((_) {}, onError: (_) {}),
        ]);
        await Future<void>.delayed(Duration.zero);
        expect(signals, hasLength(1));
        expect(tokens.token, isNull);

        await api.saveToken('fresh');
        await api.get('/wallet').then((_) {}, onError: (_) {});
        await Future<void>.delayed(Duration.zero);
        expect(signals, hasLength(2), reason: 'a new token re-arms the report');
      },
    );

    test('a 401 never clears a newer token saved meanwhile', () async {
      final gate = Completer<void>();
      final reached = Completer<void>();
      adapter.on('GET', '/wallet', (_) async {
        reached.complete();
        await gate.future;
        return FakeResponse.json(401, {'message': 'Unauthenticated.'});
      });
      final pending = api.get('/wallet').then((_) {}, onError: (_) {});
      await reached.future;
      await api.saveToken('newer');
      gate.complete();
      await pending;
      expect(tokens.token, 'newer');
    });

    test(
      'clearToken suppresses the expiry report of in-flight calls',
      () async {
        final gate = Completer<void>();
        final reached = Completer<void>();
        adapter.on('GET', '/wallet', (_) async {
          reached.complete();
          await gate.future;
          return FakeResponse.json(401, {});
        });
        final signals = <SessionSignal>[];
        final subscription = api.sessionSignals.listen(signals.add);
        addTearDown(subscription.cancel);
        final pending = api.get('/wallet').then((_) {}, onError: (_) {});
        await reached.future;
        await api.clearToken();
        gate.complete();
        await pending;
        await Future<void>.delayed(Duration.zero);
        expect(signals, isEmpty);
      },
    );

    test('a 403 gate reports AccessGated and keeps the token', () async {
      adapter
        ..reply('GET', '/home', 403, {
          'message': 'Your profile is being verified.',
          'code': 'verification_pending',
        })
        ..reply('GET', '/wallet', 403, {
          'message': 'Not allowed.',
          'reason': 'platform_disabled',
        });
      final signals = <SessionSignal>[];
      final subscription = api.sessionSignals.listen(signals.add);
      addTearDown(subscription.cancel);
      await expectLater(
        api.get('/home'),
        throwsA(_apiError(ApiErrorKind.forbidden, status: 403)),
      );
      await expectLater(
        api.get('/wallet'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.reason,
            'reason',
            'platform_disabled',
          ),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(signals, [
        const AccessGated(
          code: AccessGated.verificationPending,
          serverMessage: 'Your profile is being verified.',
        ),
      ]);
      expect(tokens.token, 'abc123');
    });

    test(
      '403 account lock codes report AccessGated and keep the token',
      () async {
        adapter
          ..reply('GET', '/wallet', 403, {
            'message': 'Your account has been deactivated.',
            'code': 'account_deactivated',
          })
          ..reply('GET', '/home', 403, {
            'message': 'Your account is no longer verified.',
            'code': 'account_unverified',
          });
        final signals = <SessionSignal>[];
        final subscription = api.sessionSignals.listen(signals.add);
        addTearDown(subscription.cancel);
        await expectLater(api.get('/wallet'), throwsA(anything));
        await expectLater(api.get('/home'), throwsA(anything));
        await Future<void>.delayed(Duration.zero);
        expect(signals, [
          const AccessGated(
            code: AccessGated.accountDeactivated,
            serverMessage: 'Your account has been deactivated.',
          ),
          const AccessGated(
            code: AccessGated.accountUnverified,
            serverMessage: 'Your account is no longer verified.',
          ),
        ]);
        expect(tokens.token, 'abc123');
      },
    );

    test('an unreadable 2xx body is a badResponse', () async {
      adapter.on('GET', '/wallet', (_) => const FakeResponse(200, 'oops'));
      await expectLater(
        api.get('/wallet'),
        throwsA(_apiError(ApiErrorKind.badResponse, status: 200)),
      );
    });

    test('a JSON list answer is wrapped as data', () async {
      adapter.on('GET', '/wallet', (_) => const FakeResponse(200, '[1,2]'));
      expect(await api.get('/wallet'), {
        'data': [1, 2],
      });
    });

    test('release builds refuse a non-HTTPS address before sending', () async {
      final insecure = testClient(
        adapter,
        tokens: tokens,
        requireHttps: true,
        env: const AppEnv(apiBaseUrl: 'http://api.test'),
      );
      addTearDown(insecure.dispose);
      await expectLater(
        insecure.get('/wallet'),
        throwsA(_apiError(ApiErrorKind.insecureConnection)),
      );
      expect(adapter.requests, isEmpty);
    });

    test('the whole-request deadline turns a stalled call into a timeout', () {
      final slow = testClient(
        adapter,
        tokens: tokens,
        timeout: const Duration(milliseconds: 30),
      );
      addTearDown(slow.dispose);
      adapter.on('GET', '/slow', (_) => Completer<FakeResponse>().future);
      return expectLater(
        slow.get('/slow'),
        throwsA(_apiError(ApiErrorKind.timeout)),
      );
    });

    test('postForm sends url-encoded fields with the bearer token', () async {
      adapter.reply('POST', '/api/broadcasting/auth', 200, {'auth': 'k:sig'});
      final response = await api.postForm(
        'https://api.test/api/broadcasting/auth',
        {'socket_id': '1.2', 'channel_name': 'private-App.Models.User.3'},
      );
      final request = adapter.requests.single;
      expect(response['auth'], 'k:sig');
      expect(request.uri.toString(), 'https://api.test/api/broadcasting/auth');
      expect(request.headers['authorization'], 'Bearer abc123');
      expect(
        request.headers['content-type'],
        contains('application/x-www-form-urlencoded'),
      );
      expect(Uri.splitQueryString(request.body!), {
        'socket_id': '1.2',
        'channel_name': 'private-App.Models.User.3',
      });
    });

    test('the debug logger redacts credentials and personal fields', () {
      expect(
        ApiLogger.redactHeaders({'Authorization': 'Bearer x', 'Accept': 'a'}),
        {'Authorization': '***', 'Accept': 'a'},
      );
      final body = jsonDecode(
        ApiLogger.redactBody(
              jsonEncode({
                'phone': '+919999999999',
                'otp': '123456',
                'nested': {'token': 't', 'city': 'Pune'},
              }),
            )!
            as String,
      );
      expect(body, {
        'phone': '***',
        'otp': '***',
        'nested': {'token': '***', 'city': 'Pune'},
      });
      final play = jsonDecode(
        ApiLogger.redactBody(
              jsonEncode({
                'purchase_token': 'pt',
                'external_transaction_token': 'et',
                'obfuscated_account_id': 'acc',
                'product_id': 'coins_starter',
              }),
            )!
            as String,
      );
      expect(play, {
        'purchase_token': '***',
        'external_transaction_token': '***',
        'obfuscated_account_id': '***',
        'product_id': 'coins_starter',
      });
      final lines = <String?>[];
      final logger = ApiLogger(
        ApiLogMode.full,
        enabled: false,
        sink: (message, {wrapWidth}) => lines.add(message),
      );
      expect(logger.enabled, isFalse);
      expect(lines, isEmpty);
    });
  });
}
