
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/api/api_exception.dart';
import 'package:luvzy_app/core/api/dio_api_client.dart';
import 'package:luvzy_app/core/config/app_env.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/core/text/text.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/core/memory_token_store.dart';

DioApiClient _client(FakeHttpAdapter adapter, {String? appVersion}) =>
    DioApiClient(
      tokenStore: MemoryTokenStore('t'),
      env: const AppEnv(apiBaseUrl: testApiBase),
      adapter: adapter,
      requireHttps: false,
      appVersion: appVersion,
    );

void main() {
  late FakeHttpAdapter adapter;

  setUp(() => adapter = FakeHttpAdapter());

  test('sends X-App-Version when the version is known', () async {
    final api = _client(adapter, appVersion: '1.4.2');
    addTearDown(api.dispose);
    adapter.reply('GET', '/ping', 200, {'ok': true});
    await api.get('/ping', auth: false);
    expect(adapter.requests.single.headers['x-app-version'], '1.4.2');
  });

  test('omits X-App-Version when the version is unknown', () async {
    final api = _client(adapter);
    addTearDown(api.dispose);
    adapter.reply('GET', '/ping', 200, {'ok': true});
    await api.get('/ping', auth: false);
    expect(
      adapter.requests.single.headers.containsKey('x-app-version'),
      isFalse,
    );
  });

  test('426 is updateRequired and fires an app status hint', () async {
    final api = _client(adapter, appVersion: '1.0.0');
    addTearDown(api.dispose);
    var hints = 0;
    final subscription = api.appStatusHints.listen((_) => hints++);
    addTearDown(subscription.cancel);
    adapter.reply('GET', '/wallet', 426, {
      'code': 'app_update_required',
      'message': 'Update LUVZY',
      'update': {'latest_version': '2.0.0'},
    });
    await expectLater(
      api.get('/wallet', auth: false),
      throwsA(
        isA<ApiException>()
            .having((e) => e.kind, 'kind', ApiErrorKind.updateRequired)
            .having((e) => e.statusCode, 'status', 426)
            .having((e) => e.code, 'code', 'app_update_required')
            .having(
              (e) => e.toFailure().kind,
              'failure',
              FailureKind.updateRequired,
            ),
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect(hints, 1);
  });

  test('503 app_maintenance hints; a plain 503 does not', () async {
    final api = _client(adapter);
    addTearDown(api.dispose);
    var hints = 0;
    final subscription = api.appStatusHints.listen((_) => hints++);
    addTearDown(subscription.cancel);
    adapter.reply('GET', '/a', 503, {
      'code': 'app_maintenance',
      'message': 'Down',
      'maintenance': {'enabled': true},
    });
    adapter.reply('GET', '/b', 503, {'message': 'Busy'});
    await expectLater(api.get('/a', auth: false), throwsA(isA<ApiException>()));
    await expectLater(api.get('/b', auth: false), throwsA(isA<ApiException>()));
    await Future<void>.delayed(Duration.zero);
    expect(hints, 1);
  });

  test('the status read itself never hints', () async {
    final api = _client(adapter);
    addTearDown(api.dispose);
    var hints = 0;
    final subscription = api.appStatusHints.listen((_) => hints++);
    addTearDown(subscription.cancel);
    adapter.reply('GET', '/app-status', 503, {'code': 'app_maintenance'});
    await expectLater(
      api.get('/app-status', auth: false),
      throwsA(isA<ApiException>()),
    );
    await Future<void>.delayed(Duration.zero);
    expect(hints, 0);
  });

  test('the failure for updateRequired has a plain message', () {
    expect(
      appText.failureMessage(const Failure(FailureKind.updateRequired)),
      appText.errorsUpdateRequired,
    );
  });
}
