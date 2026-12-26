import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/app_env.dart';

typedef LogSink = void Function(String? message, {int? wrapWidth});

/// Debug-only API log. Prints nothing in release builds or when [mode] is
/// [ApiLogMode.off]. Credentials and personal fields are always redacted.
class ApiLogger extends Interceptor {
  ApiLogger(this.mode, {this.enabled = kDebugMode, LogSink? sink})
    : sink = sink ?? debugPrint;

  final ApiLogMode mode;

  /// False in release builds.
  final bool enabled;
  final LogSink sink;

  static const _startedAt = 'luvzy_log_started_at';
  static const _redacted = '***';

  /// The profile key in a random-call photo URL path: it names a host, so it
  /// is hidden like `profile_key`.
  static final _hostPhotoKey = RegExp(r'(random-call-profiles/)[^/?#\s"]+');

  /// Header names never printed.
  static const _secretHeaders = {'authorization', 'cookie', 'set-cookie'};

  /// Body fields never printed (tokens, codes, contact and bank details).
  static const _secretFields = {
    'token',
    'auth',
    'otp',
    'password',
    'phone',
    'email',
    'registration_token',
    'challenge_id',
    'socket_id',
    'account_number',
    'ifsc',
    'ifsc_code',
    'razorpay_signature',
    'razorpay_payment_id',
    // Random Call: a profile key names a host; the match token proves a match;
    // `exclude` lists the profile keys of the hosts already shown.
    'profile_key',
    'match_token',
    'exclude',
    'purchase_token',
    'external_transaction_token',
    'obfuscated_account_id',
  };

  bool get _active => enabled && mode != ApiLogMode.off;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (_active) {
      options.extra[_startedAt] = DateTime.now().millisecondsSinceEpoch;
      if (mode == ApiLogMode.full) {
        sink(
          '→ ${options.method} ${options.uri.path}'
          ' headers=${redactHeaders(options.headers)}'
          ' body=${redactBody(options.data)}',
        );
      }
    }
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    if (_active) {
      final options = response.requestOptions;
      final started = options.extra[_startedAt];
      final ms = started is int
          ? DateTime.now().millisecondsSinceEpoch - started
          : null;
      final line = StringBuffer(
        '← ${options.method} ${options.uri.path} ${response.statusCode}'
        '${ms == null ? '' : ' ${ms}ms'}',
      );
      if (mode == ApiLogMode.full) {
        line.write(' body=${redactBody(response.data)}');
      }
      sink(line.toString());
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (_active) {
      sink(
        '✕ ${err.requestOptions.method} ${err.requestOptions.uri.path}'
        ' ${err.type.name}',
      );
    }
    handler.next(err);
  }

  /// [headers] with credentials replaced.
  static Map<String, Object?> redactHeaders(Map<String, Object?> headers) => {
    for (final entry in headers.entries)
      entry.key: _secretHeaders.contains(entry.key.toLowerCase())
          ? _redacted
          : entry.value,
  };

  /// [body] (JSON text, map, list or form) with secret fields replaced.
  static Object? redactBody(Object? body) {
    if (body is FormData) {
      return {
        for (final field in body.fields)
          field.key: _secretFields.contains(field.key)
              ? _redacted
              : field.value,
        for (final file in body.files) file.key: '<file ${file.value.length}B>',
      };
    }
    if (body is String) {
      final trimmed = body.trim();
      if (trimmed.isEmpty) return '';
      try {
        return jsonEncode(_redactValue(jsonDecode(trimmed)));
      } on FormatException {
        return '<${trimmed.length} chars>';
      }
    }
    return _redactValue(body);
  }

  static Object? _redactValue(Object? value) {
    if (value is Map) {
      return {
        for (final entry in value.entries)
          '${entry.key}': _secretFields.contains('${entry.key}'.toLowerCase())
              ? _redacted
              : _redactValue(entry.value),
      };
    }
    if (value is List) return [for (final item in value) _redactValue(item)];
    if (value is String) {
      return value.replaceAllMapped(_hostPhotoKey, (m) => '${m[1]}$_redacted');
    }
    return value;
  }
}
