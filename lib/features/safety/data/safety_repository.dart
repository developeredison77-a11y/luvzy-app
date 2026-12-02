import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/customer_api.dart';
import '../../../core/utils/json_read.dart';
import 'safety_models.dart';

final safetyRepositoryProvider = Provider<SafetyRepository>(
  (ref) => SafetyRepository(ref.watch(customerApiProvider)),
);

/// Blocking, reporting and account closure
/// (`luvzy-backend/docs/member-safety-account-api.md`).
class SafetyRepository {
  const SafetyRepository(this._api);
  final CustomerApi _api;

  /// `GET /safety/blocked?include=chat`, newest block first. Messages-only
  /// blocks are included (a member who is also fully blocked is listed once,
  /// as a full block).
  Future<BlockedPage> blocked({int page = 1, int perPage = 20}) async {
    final response = await _api.get(
      '/safety/blocked',
      query: {'include': 'chat', 'page': page, 'per_page': perPage},
    );
    final meta = asMap(response['meta']);
    return BlockedPage(
      items: asList(response['data'])
          .map((e) => BlockedMember.fromJson(e, resolveUrl: _api.resolveUrl))
          .where((m) => m.id > 0)
          .toList(growable: false),
      currentPage: asInt(meta['current_page'], 1),
      lastPage: asInt(meta['last_page'], 1),
      total: asInt(meta['total']),
    );
  }

  /// `DELETE /safety/blocked/{id}` (idempotent). `?scope=chat` removes only
  /// a messages block; without it the block on LUVZY is removed.
  Future<void> unblock(int id, {BlockScope scope = BlockScope.all}) async {
    await _api.delete(
      '/safety/blocked/$id',
      query: scope == BlockScope.chat ? const {'scope': 'chat'} : null,
    );
  }

  /// `POST /safety/reports`. A repeat of an open report is answered with 200
  /// and `duplicate: true`.
  Future<ReportResult> report({
    required int userId,
    required String category,
    String details = '',
    bool block = false,
  }) async {
    final text = details.trim();
    final response = await _api.post(
      '/safety/reports',
      body: {
        'user_id': userId,
        'category': category,
        if (text.isNotEmpty) 'details': text,
        if (block) 'block': true,
      },
    );
    return ReportResult(
      id: asInt(asMap(response['data'])['id']),
      duplicate: asBool(response['duplicate']),
      blocked: asBool(response['blocked']),
    );
  }

  /// `POST /account/deletion`. On success the server has revoked every token,
  /// so the local one is dropped too. Returns the server's confirmation.
  Future<String> closeAccount({String reason = ''}) async {
    final text = reason.trim();
    final response = await _api.post(
      '/account/deletion',
      body: {
        'confirmation': accountClosureConfirmation,
        if (text.isNotEmpty) 'reason': text,
      },
    );
    await _api.clearSession();
    return asString(response['message'], 'Your account has been closed.');
  }
}
