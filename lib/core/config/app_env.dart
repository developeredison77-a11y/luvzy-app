import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// How much of each API call the debug logger prints (`API_LOG` in `.env`).
/// Logging never runs in release builds.
enum ApiLogMode {
  /// Nothing is printed.
  off,

  /// Method, path, status and duration.
  basic,

  /// [basic] plus redacted headers and bodies.
  full,
}

/// Typed view of the public values in `.env` (see `.env.example`).
///
/// `.env` ships inside the app, so it only ever holds public values: the API
/// address, the Reverb public key/host/port/scheme/origin and feature flags.
/// When `.env` was not loaded (tests) every value falls back to its default.
class AppEnv extends Equatable {
  const AppEnv({
    this.apiBaseUrl = defaultApiBaseUrl,
    this.reverbAppKey = '',
    this.reverbHost = '',
    this.reverbPort = 443,
    this.reverbScheme = 'https',
    this.reverbOrigin = '',
    this.razorpayCheckoutEnabled = false,
    this.sideloadTestBilling = false,
    this.userChoiceBilling = false,
    this.apiLogMode = ApiLogMode.off,
  });

  /// Reads the loaded `.env`, or the defaults when it was not loaded.
  factory AppEnv.fromDotenv() =>
      AppEnv.fromMap(dotenv.isInitialized ? dotenv.env : const {});

  /// [releaseMode] defaults to [kReleaseMode]; tests pass it to cover release.
  factory AppEnv.fromMap(
    Map<String, String> values, {
    bool releaseMode = kReleaseMode,
  }) {
    String read(String key) => values[key]?.trim() ?? '';
    final base = read('LUVZY_API_BASE_URL');
    final scheme = read('REVERB_SCHEME').toLowerCase();
    return AppEnv(
      apiBaseUrl: _withoutTrailingSlash(
        base.isEmpty ? defaultApiBaseUrl : base,
      ),
      reverbAppKey: read('REVERB_APP_KEY'),
      reverbHost: read('REVERB_HOST'),
      reverbPort: int.tryParse(read('REVERB_PORT')) ?? 443,
      reverbScheme: scheme == 'http' ? 'http' : 'https',
      reverbOrigin: _withoutTrailingSlash(read('REVERB_ORIGIN')),
      // Only the literal `true` unlocks checkout; anything else keeps it off.
      // Release builds ignore it (Razorpay Test Mode is for sideloaded debug only).
      razorpayCheckoutEnabled:
          !releaseMode && read('LUVZY_RAZORPAY_CHECKOUT') == 'true',
      // Only the literal `true`; the wallet module also ignores it in release
      // builds, and the release script rejects it.
      sideloadTestBilling:
          !releaseMode && read('LUVZY_SIDELOAD_TEST_BILLING') == 'true',
      // Only the literal `true`. Release builds ignore it and the release script
      // rejects it: the Android app sells coins through Google Play Billing only.
      userChoiceBilling:
          !releaseMode && read('LUVZY_USER_CHOICE_BILLING') == 'true',
      apiLogMode: switch (read('API_LOG').toLowerCase()) {
        'basic' => ApiLogMode.basic,
        'full' => ApiLogMode.full,
        _ => ApiLogMode.off,
      },
    );
  }

  /// Why [apiBaseUrl] is unfit for a release build, or null when it is fine:
  /// it must be `https` and not a local or emulator host. Pure, so tests can
  /// cover it; `main()` calls it under `kReleaseMode` and fails fast.
  static String? releaseApiBaseUrlProblem(String apiBaseUrl) {
    final uri = Uri.tryParse(apiBaseUrl);
    if (uri == null || !uri.hasAuthority || uri.host.isEmpty) {
      return 'LUVZY_API_BASE_URL is not a valid URL';
    }
    if (uri.scheme != 'https') return 'LUVZY_API_BASE_URL must use https';
    const localHosts = {'localhost', '127.0.0.1', '10.0.2.2', '0.0.0.0', '::1'};
    if (localHosts.contains(uri.host.toLowerCase())) {
      return 'LUVZY_API_BASE_URL must not point at a local host';
    }
    return null;
  }

  /// The Android emulator's address for the host machine.
  static const defaultApiBaseUrl = 'http://10.0.2.2:8002';

  /// API origin without a trailing slash, for example `https://api.luvzy.in`.
  final String apiBaseUrl;
  final String reverbAppKey;
  final String reverbHost;
  final int reverbPort;

  /// `https` (socket over `wss`) or `http` (socket over `ws`).
  final String reverbScheme;

  /// Value of the socket's `Origin` header. Empty means the API origin.
  final String reverbOrigin;

  /// Razorpay coin checkout lock. Off unless `.env` says exactly `true`.
  final bool razorpayCheckoutEnabled;

  /// Sideloaded debug build buying coins in Razorpay TEST mode without the Play
  /// billing choice. Locks: ignored in release builds (`kReleaseMode`), needs
  /// [razorpayCheckoutEnabled], rejected by `tool/build_android_release.sh`, and
  /// the server only accepts it with APP_ENV local/testing, a dev-host APP_URL,
  /// test mode and an `rzp_test_` key. Off unless `.env` says exactly `true`.
  final bool sideloadTestBilling;

  /// Google Play user choice billing (Razorpay next to Play, India). Debug and
  /// profile builds only: release builds ignore it and `tool/build_android_release.sh`
  /// rejects it (launch decision: Google Play Billing only). The server still
  /// needs `alternative_billing`. Off unless `.env` says exactly `true`.
  final bool userChoiceBilling;
  final ApiLogMode apiLogMode;

  /// Whether the realtime socket can be used. Without it the app relies on
  /// its polling fallbacks.
  bool get realtimeConfigured =>
      reverbAppKey.isNotEmpty && reverbHost.isNotEmpty;

  /// `wss` or `ws`.
  String get socketScheme => reverbScheme == 'http' ? 'ws' : 'wss';

  /// The `Origin` header the socket sends (Reverb checks it).
  String get socketOrigin {
    if (reverbOrigin.isNotEmpty) return reverbOrigin;
    final api = Uri.tryParse(apiBaseUrl);
    if (api == null || !api.hasAuthority) return apiBaseUrl;
    return api.hasPort && !_isDefaultPort(api)
        ? '${api.scheme}://${api.host}:${api.port}'
        : '${api.scheme}://${api.host}';
  }

  static bool _isDefaultPort(Uri uri) =>
      (uri.scheme == 'https' && uri.port == 443) ||
      (uri.scheme == 'http' && uri.port == 80);

  static String _withoutTrailingSlash(String value) =>
      value.replaceAll(RegExp(r'/+$'), '');

  @override
  List<Object?> get props => [
    apiBaseUrl,
    reverbAppKey,
    reverbHost,
    reverbPort,
    reverbScheme,
    reverbOrigin,
    razorpayCheckoutEnabled,
    sideloadTestBilling,
    userChoiceBilling,
    apiLogMode,
  ];
}
