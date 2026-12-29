import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/api/api_support.dart';
import 'package:luvzy_app/core/config/app_env.dart';

void main() {
  test('defaults apply when .env is not loaded', () {
    final env = AppEnv.fromDotenv();
    expect(env.apiBaseUrl, AppEnv.defaultApiBaseUrl);
    expect(env.realtimeConfigured, isFalse);
    expect(env.razorpayCheckoutEnabled, isFalse);
    expect(env.apiLogMode, ApiLogMode.off);
  });

  test('reads every value and trims the base URL', () {
    final env = AppEnv.fromMap({
      'LUVZY_API_BASE_URL': ' https://api.luvzy.test/ ',
      'REVERB_APP_KEY': 'key',
      'REVERB_HOST': 'ws.luvzy.test',
      'REVERB_PORT': '8080',
      'REVERB_SCHEME': 'http',
      'REVERB_ORIGIN': 'https://app.luvzy.test',
      'LUVZY_RAZORPAY_CHECKOUT': 'true',
      'API_LOG': 'basic',
    });
    expect(env.apiBaseUrl, 'https://api.luvzy.test');
    expect(env.realtimeConfigured, isTrue);
    expect(env.reverbPort, 8080);
    expect(env.socketScheme, 'ws');
    expect(env.socketOrigin, 'https://app.luvzy.test');
    expect(env.razorpayCheckoutEnabled, isTrue);
    expect(env.apiLogMode, ApiLogMode.basic);
  });

  test('only the literal true unlocks Razorpay checkout', () {
    for (final value in ['TRUE', '1', 'yes', ' false', '']) {
      expect(
        AppEnv.fromMap({
          'LUVZY_RAZORPAY_CHECKOUT': value,
        }).razorpayCheckoutEnabled,
        isFalse,
        reason: value,
      );
    }
  });

  test('release mode ignores both Razorpay flags', () {
    final values = {
      'LUVZY_RAZORPAY_CHECKOUT': 'true',
      'LUVZY_SIDELOAD_TEST_BILLING': 'true',
    };
    final release = AppEnv.fromMap(values, releaseMode: true);
    expect(release.razorpayCheckoutEnabled, isFalse);
    expect(release.sideloadTestBilling, isFalse);
    final debug = AppEnv.fromMap(values, releaseMode: false);
    expect(debug.razorpayCheckoutEnabled, isTrue);
    expect(debug.sideloadTestBilling, isTrue);
  });

  test('user choice billing: only the literal true, never in release', () {
    expect(AppEnv.fromMap(const {}).userChoiceBilling, isFalse);
    expect(AppEnv.fromDotenv().userChoiceBilling, isFalse);
    for (final value in ['TRUE', '1', 'yes', ' false', 'false', '']) {
      expect(
        AppEnv.fromMap({'LUVZY_USER_CHOICE_BILLING': value}).userChoiceBilling,
        isFalse,
        reason: value,
      );
    }
    const values = {'LUVZY_USER_CHOICE_BILLING': ' true '};
    expect(AppEnv.fromMap(values).userChoiceBilling, isTrue);
    expect(
      AppEnv.fromMap(values, releaseMode: false).userChoiceBilling,
      isTrue,
    );
    expect(
      AppEnv.fromMap(values, releaseMode: true).userChoiceBilling,
      isFalse,
    );
    expect(
      AppEnv.fromMap(values, releaseMode: true).razorpayCheckoutEnabled,
      isFalse,
    );
  });

  test('release API URL guard rejects cleartext and local hosts', () {
    for (final url in [
      'http://api.luvzy.in',
      'https://localhost',
      'https://127.0.0.1:8002',
      'https://10.0.2.2',
      AppEnv.defaultApiBaseUrl,
      '',
      'api.luvzy.in',
    ]) {
      expect(AppEnv.releaseApiBaseUrlProblem(url), isNotNull, reason: url);
    }
    expect(AppEnv.releaseApiBaseUrlProblem('https://api.luvzy.in'), isNull);
    expect(
      AppEnv.releaseApiBaseUrlProblem('https://api.luvzy.in:8443'),
      isNull,
    );
  });

  test('the socket origin defaults to the API origin', () {
    expect(
      const AppEnv(apiBaseUrl: 'https://api.luvzy.test').socketOrigin,
      'https://api.luvzy.test',
    );
    expect(
      const AppEnv(apiBaseUrl: 'http://10.0.2.2:8002').socketOrigin,
      'http://10.0.2.2:8002',
    );
    expect(const AppEnv().socketScheme, 'wss');
  });

  test('ApiSupport builds the mobile API root and broadcasting URL', () {
    ApiSupport.configure(const AppEnv(apiBaseUrl: 'https://api.luvzy.test'));
    expect(ApiSupport.apiBase, 'https://api.luvzy.test/api/mobile/v1');
    expect(
      ApiSupport.broadcastingAuthUrl,
      'https://api.luvzy.test/api/broadcasting/auth',
    );
    expect(ApiSupport.document(ApiSupport.documentFaq), '/documents/faq');
  });
}
