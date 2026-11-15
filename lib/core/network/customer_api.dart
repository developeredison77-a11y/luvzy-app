import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

const _apiBase = String.fromEnvironment(
  'LUVZY_API_BASE_URL',
  defaultValue: 'http://10.0.2.2:8002',
);

final customerApiProvider = Provider<CustomerApi>((ref) => CustomerApi());
final notificationInboxProvider = FutureProvider<Map<String, Object?>>(
  (ref) => ref.read(customerApiProvider).inbox(),
);

class CustomerApi {
  CustomerApi({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _tokenKey = 'luvzy_customer_api_token';
  final FlutterSecureStorage _storage;

  Future<Map<String, Object?>> requestLoginOtp({required String phone}) async =>
      _request(
        'POST',
        '/app/auth/otp/request',
        body: {'phone': phone},
        withAuth: false,
      );

  Future<Map<String, Object?>> cities() =>
      _request('GET', '/app/cities', withAuth: false);

  Future<Map<String, Object?>> loginWithOtp({
    required String phone,
    required String challengeId,
    required String otp,
  }) => _authenticate('/app/auth/otp/verify', {
    'phone': phone,
    'challenge_id': challengeId,
    'otp': otp,
  });

  Future<Map<String, Object?>> requestPhoneLinkOtp({
    required String email,
    required String password,
    required String phone,
  }) async => _request(
    'POST',
    '/app/auth/phone/link/request',
    body: {'email': email, 'password': password, 'phone': phone},
    withAuth: false,
  );

  Future<Map<String, Object?>> linkPhoneWithOtp({
    required String phone,
    required String challengeId,
    required String otp,
  }) => _authenticate('/app/auth/phone/link/verify', {
    'phone': phone,
    'challenge_id': challengeId,
    'otp': otp,
  });

  Future<Map<String, Object?>> register(Map<String, Object?> data) =>
      _authenticate('/app/auth/register', data);

  Future<Map<String, Object?>> _authenticate(
    String path,
    Map<String, Object?> data,
  ) async {
    final response = await _request('POST', path, body: data, withAuth: false);
    if (response['registration_required'] == true) return response;
    final token = response['token'] as String?;
    if (token == null || token.isEmpty) {
      throw const CustomerApiException(
        'The account service did not issue a mobile session token.',
      );
    }
    await _storage.write(key: _tokenKey, value: token);
    return Map<String, Object?>.from(response['user'] as Map);
  }

  Future<Map<String, Object?>> inbox() async {
    final response = await _request('GET', '/notifications');
    return response;
  }

  Future<void> markRead(int id) async =>
      _request('PATCH', '/notifications/$id/read');

  Future<void> markAllRead() async =>
      _request('PATCH', '/notifications/read-all');

  Future<void> setNotificationsEnabled(bool enabled) async => _request(
    'PATCH',
    '/notification-preferences',
    body: {'notifications_enabled': enabled},
  );

  Future<void> logout() async {
    try {
      await _request('POST', '/app/auth/logout');
    } finally {
      await _storage.delete(key: _tokenKey);
    }
  }

  Future<Map<String, Object?>> _request(
    String method,
    String path, {
    Map<String, Object?>? body,
    bool withAuth = true,
  }) async {
    final client = HttpClient();
    try {
      final uri = Uri.parse('$_apiBase/api/v1$path');
      final request = await client.openUrl(method, uri);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      if (body != null) {
        request.headers.contentType = ContentType.json;
        request.write(jsonEncode(body));
      }
      if (withAuth) {
        final token = await _storage.read(key: _tokenKey);
        if (token == null || token.isEmpty) {
          throw const CustomerApiException('Sign in to load your LUVZY inbox.');
        }
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      }
      final response = await request.close();
      final payload = jsonDecode(await response.transform(utf8.decoder).join());
      final result = Map<String, Object?>.from(payload as Map);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final rawErrors = result['errors'];
        final fieldErrors = <String, List<String>>{};
        if (rawErrors is Map) {
          for (final entry in rawErrors.entries) {
            if (entry.value is List) {
              fieldErrors[entry.key.toString()] = (entry.value as List)
                  .map((value) => value.toString())
                  .toList(growable: false);
            }
          }
        }
        throw CustomerApiException(
          result['message']?.toString() ?? '',
          fieldErrors: fieldErrors,
          fromApi: true,
        );
      }
      return result;
    } on CustomerApiException {
      rethrow;
    } on SocketException {
      throw const CustomerApiException(
        'Could not reach LUVZY. Check the API address and connection.',
      );
    } on HttpException {
      throw const CustomerApiException(
        'The LUVZY service could not complete this request.',
      );
    } on FormatException {
      throw const CustomerApiException(
        'The LUVZY service returned an unreadable response.',
      );
    } finally {
      client.close(force: true);
    }
  }
}

class CustomerApiException implements Exception {
  const CustomerApiException(
    this.message, {
    this.fieldErrors = const {},
    this.fromApi = false,
  });
  final String message;
  final Map<String, List<String>> fieldErrors;
  final bool fromApi;

  @override
  String toString() => message;
}
