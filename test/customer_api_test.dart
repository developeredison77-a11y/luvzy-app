import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/network/customer_api.dart';

import 'support/fakes.dart';

void main() {
  late FakeTransport transport;
  late MemoryTokenStore tokens;
  late CustomerApi api;

  setUp(() {
    transport = FakeTransport();
    tokens = MemoryTokenStore('abc123');
    api = testApi(transport, tokens: tokens);
  });

  test(
    'GET sends bearer token, JSON accept header and encoded query',
    () async {
      transport.reply('GET', '/wallet/transactions', 200, {'data': []});
      await api.get('/wallet/transactions', query: {'page': 2, 'per_page': 20});
      final request = transport.requests.single;
      expect(request.method, 'GET');
      expect(
        request.uri.toString(),
        'https://api.test/api/v1/wallet/transactions?page=2&per_page=20',
      );
      expect(request.headers['authorization'], 'Bearer abc123');
      expect(request.headers['accept'], 'application/json');
      expect(request.body, isNull);
      expect(request.timeout, const Duration(seconds: 20));
    },
  );

  test('requests carry X-Client-Platform: android, ios on iOS', () async {
    transport.reply('GET', '/wallet', 200, {'data': {}});
    await api.get('/wallet');
    expect(transport.requests.last.headers['X-Client-Platform'], 'android');
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await api.get('/wallet');
    expect(transport.requests.last.headers['X-Client-Platform'], 'ios');
  });

  test('POST and PATCH send JSON bodies with a JSON content type', () async {
    transport
      ..reply('POST', '/calls', 201, {'data': {}})
      ..reply('PATCH', '/notification-preferences', 200, {});
    await api.post('/calls', body: {'type': 'video', 'random': true});
    await api.patch('/notification-preferences', body: {'a': 1});
    final post = transport.requests.first;
    expect(post.headers['content-type'], contains('application/json'));
    expect(transport.bodyOf(post), {'type': 'video', 'random': true});
    expect(transport.requests.last.method, 'PATCH');
  });

  test('unauthenticated calls do not reach the network', () async {
    tokens.token = null;
    await expectLater(
      api.get('/wallet'),
      throwsA(
        isA<CustomerApiException>().having((e) => e.statusCode, 'status', 401),
      ),
    );
    expect(transport.requests, isEmpty);
  });

  test('422 exposes the message and per-field errors', () async {
    transport.reply('POST', '/wallet/orders', 422, {
      'message': 'The package id field is invalid.',
      'errors': {
        'package_id': ['The selected package id is invalid.'],
      },
    });
    try {
      await api.post('/wallet/orders', body: {'package_id': 9});
      fail('should throw');
    } on CustomerApiException catch (error) {
      expect(error.statusCode, 422);
      expect(error.message, 'The package id field is invalid.');
      expect(error.fieldErrors['package_id'], [
        'The selected package id is invalid.',
      ]);
      expect(error.fromApi, isTrue);
    }
  });

  test('422 keeps extra fields such as required_coins and balance', () async {
    transport.reply('POST', '/calls', 422, {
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
    } on CustomerApiException catch (error) {
      expect(error.requiredCoins, 40);
      expect(error.balance, 10);
      expect(error.data['required_coins'], 40);
    }
  });

  test('409 and 503 surface the server message', () async {
    transport
      ..reply('POST', '/calls', 409, {'message': 'Ananya is busy right now.'})
      ..reply('POST', '/wallet/orders', 503, {'message': 'Payments are off.'});
    await expectLater(
      api.post('/calls'),
      throwsA(
        isA<CustomerApiException>()
            .having((e) => e.isConflict, 'conflict', isTrue)
            .having((e) => e.message, 'message', 'Ananya is busy right now.'),
      ),
    );
    await expectLater(
      api.post('/wallet/orders'),
      throwsA(
        isA<CustomerApiException>()
            .having((e) => e.isUnavailable, 'unavailable', isTrue)
            .having((e) => e.message, 'message', 'Payments are off.'),
      ),
    );
  });

  test(
    '401 on an authenticated request clears the token and notifies',
    () async {
      transport.reply('GET', '/app/auth/me', 401, {
        'message': 'Unauthenticated.',
      });
      final notified = expectLater(api.unauthorized, emits(anything));
      await expectLater(
        api.me(),
        throwsA(
          isA<CustomerApiException>().having(
            (e) => e.isUnauthorized,
            'u',
            isTrue,
          ),
        ),
      );
      await notified;
      expect(tokens.token, isNull);
    },
  );

  test('non-JSON error pages fall back to a readable message', () async {
    transport.on(
      'GET',
      '/wallet',
      (_) => const ApiResponse(502, '<html>Bad gateway</html>'),
    );
    try {
      await api.get('/wallet');
      fail('should throw');
    } on CustomerApiException catch (error) {
      expect(error.statusCode, 502);
      expect(error.message, 'This feature is temporarily unavailable.');
    }
  });

  test('empty success bodies decode to an empty map', () async {
    transport.on('POST', '/calls/1/end', (_) => const ApiResponse(204, ''));
    expect(await api.post('/calls/1/end'), isEmpty);
  });

  test('transport failures become friendly exceptions', () async {
    transport.on('GET', '/a', (_) => throw const SocketException('down'));
    transport.on('GET', '/b', (_) => throw TimeoutException('slow'));
    await expectLater(
      api.get('/a'),
      throwsA(
        isA<CustomerApiException>().having(
          (e) => e.message,
          'message',
          contains('Could not reach LUVZY'),
        ),
      ),
    );
    await expectLater(
      api.get('/b'),
      throwsA(
        isA<CustomerApiException>().having(
          (e) => e.message,
          'message',
          contains('taking too long'),
        ),
      ),
    );
  });

  test('OTP login stores the token; registration_required does not', () async {
    tokens.token = null;
    transport.reply('POST', '/app/auth/otp/verify', 200, {
      'token': 'new-token',
      'user': {'id': 3, 'name': 'Ravi', 'profile_type': 'boy'},
    });
    final user = await api.loginWithOtp(
      phone: '+919999999999',
      challengeId: 'c',
      otp: '123456',
    );
    expect(user['name'], 'Ravi');
    expect(tokens.token, 'new-token');
    expect(
      transport.requests.single.headers.containsKey('authorization'),
      isFalse,
    );

    tokens.token = null;
    transport.reply('POST', '/app/auth/otp/verify', 202, {
      'registration_required': true,
      'registration_token': '1234567890abcdefABCDEF1234',
    });
    final pending = await api.loginWithOtp(
      phone: '+919999999999',
      challengeId: 'c',
      otp: '123456',
    );
    expect(pending['registration_required'], true);
    expect(tokens.token, isNull);
  });

  test('resolveUrl re-roots API URLs on the configured base', () {
    expect(
      api.resolveUrl('http://localhost:8002/api/v1/home/profiles/9/photo'),
      'https://api.test/api/v1/home/profiles/9/photo',
    );
    expect(
      api.resolveUrl('https://cdn.example.com/a.png'),
      'https://cdn.example.com/a.png',
    );
  });

  test('image requests carry the token only for the API origin', () async {
    final headers = await api.authHeaders();
    expect(headers, isNotEmpty);
    String? sent(String url) =>
        api.authHeadersFor(url, headers)['authorization'];
    expect(
      sent('https://api.test/api/v1/home/profiles/9/photo'),
      'Bearer abc123',
    );
    expect(sent('https://API.test:443/storage/a.jpg'), 'Bearer abc123');
    // Other host, subdomain, scheme or port: no credentials.
    expect(sent('https://cdn.example.com/a.png'), isNull);
    expect(sent('https://api.test.evil.com/a.png'), isNull);
    expect(sent('https://img.api.test/a.png'), isNull);
    expect(sent('http://api.test/a.png'), isNull);
    expect(sent('https://api.test:8443/a.png'), isNull);
    expect(sent('/relative/a.png'), isNull);
    expect(sent('not a url'), isNull);
    expect(api.isApiUrl('https://api.test/x'), isTrue);
    expect(api.isApiUrl('https://elsewhere.test/x'), isFalse);
  });

  test(
    'PUT and DELETE use their verbs; list query values repeat the key',
    () async {
      transport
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
      expect(transport.requests[0].method, 'PUT');
      expect(transport.bodyOf(transport.requests[0]), {
        'type': 'like',
        'active': true,
      });
      expect(transport.requests[1].method, 'DELETE');
      expect(transport.requests[1].body, isNull);
      expect(
        transport.requests[1].headers.containsKey('content-type'),
        isFalse,
      );
      final query = transport.requests[2].uri.queryParametersAll;
      expect(query['actions[]'], ['video', 'chat']);
      expect(query['page'], ['1']);
      expect(query.containsKey('q'), isFalse);
    },
  );

  test('postMultipart carries uploads, fields and the bearer token', () async {
    transport.reply('POST', '/home/profile/photo', 202, {'status': 'pending'});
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
    final request = transport.requests.single;
    expect(response['status'], 'pending');
    expect(request.headers['authorization'], 'Bearer abc123');
    expect(request.headers.containsKey('content-type'), isFalse);
    expect(request.fields, {'note': 'hi'});
    expect(request.uploads!.single.filename, 'me.jpg');
    expect(request.timeout, const Duration(minutes: 2));
  });

  test('the real transport writes a well-formed multipart body', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    late String contentType;
    late int contentLength;
    final received = <int>[];
    server.listen((request) async {
      contentType = request.headers.contentType.toString();
      contentLength = request.contentLength;
      await for (final chunk in request) {
        received.addAll(chunk);
      }
      request.response
        ..statusCode = 201
        ..headers.contentType = ContentType.json
        ..write('{"ok":true}');
      await request.response.close();
    });
    final real = CustomerApi(
      tokenStore: MemoryTokenStore('abc123'),
      baseUrl: 'http://127.0.0.1:${server.port}',
    );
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
      text,
      contains(
        'Content-Disposition: form-data; name="media"; filename="ab.jpg"\r\nContent-Type: image/jpeg\r\n\r\n',
      ),
    );
    final payloadAt =
        text.indexOf('image/jpeg\r\n\r\n') + 'image/jpeg\r\n\r\n'.length;
    expect(received.sublist(payloadAt, payloadAt + 4), [0, 1, 2, 255]);
  });
}
