import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/api/api_support.dart';
import 'package:luvzy_app/core/api/media_auth.dart';
import 'package:luvzy_app/core/config/app_env.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/core/memory_token_store.dart';

void main() {
  setUp(() => ApiSupport.configure(const AppEnv(apiBaseUrl: testApiBase)));

  test('resolveMediaUrl re-roots API URLs on the configured base', () {
    expect(
      ApiSupport.resolveMediaUrl(
        'http://localhost:8002/api/v1/home/profiles/9/photo',
      ),
      'https://api.test/api/v1/home/profiles/9/photo',
    );
    expect(
      ApiSupport.resolveMediaUrl('https://cdn.example.com/a.png'),
      'https://cdn.example.com/a.png',
    );
  });

  test('image requests carry the token only for the API origin', () async {
    final client = testClient(
      FakeHttpAdapter(),
      tokens: MemoryTokenStore('abc123'),
    );
    addTearDown(client.dispose);
    final media = MediaAuth(client);
    Future<String?> sent(String url) async =>
        (await media.headersFor(url))['authorization'];
    expect(
      await sent('https://api.test/api/v1/home/profiles/9/photo'),
      'Bearer abc123',
    );
    expect(await sent('https://API.test:443/storage/a.jpg'), 'Bearer abc123');
    // Other host, subdomain, scheme or port: no credentials.
    expect(await sent('https://cdn.example.com/a.png'), isNull);
    expect(await sent('https://api.test.evil.com/a.png'), isNull);
    expect(await sent('https://img.api.test/a.png'), isNull);
    expect(await sent('http://api.test/a.png'), isNull);
    expect(await sent('https://api.test:8443/a.png'), isNull);
    expect(await sent('/relative/a.png'), isNull);
    expect(await sent('not a url'), isNull);
    expect(client.isApiUrl('https://api.test/x'), isTrue);
    expect(client.isApiUrl('https://elsewhere.test/x'), isFalse);
    expect(ApiSupport.isApiUrl('https://api.test/x'), isTrue);
  });

  test('signed out, API media get no headers', () async {
    final client = testClient(FakeHttpAdapter(), tokens: MemoryTokenStore());
    addTearDown(client.dispose);
    expect(
      await MediaAuth(client).headersFor('https://api.test/api/v1/x'),
      isEmpty,
    );
  });

  test('the last API headers are known without waiting; foreign URLs need '
      'none', () async {
    final client = testClient(
      FakeHttpAdapter(),
      tokens: MemoryTokenStore('abc123'),
    );
    addTearDown(client.dispose);
    final media = MediaAuth(client);
    const api = 'https://api.test/api/v1/home/profiles/9/photo';
    expect(media.knownHeadersFor(api), isNull, reason: 'nothing read yet');
    expect(media.knownHeadersFor('https://cdn.example.com/a.png'), isEmpty);
    await media.headersFor(api);
    expect(media.knownHeadersFor(api), {'authorization': 'Bearer abc123'});
  });
}
