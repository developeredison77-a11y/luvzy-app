import '../entities/call_activity.dart';
import '../entities/call_config.dart';
import '../entities/call_record.dart';
import '../entities/call_target.dart';
import '../entities/random_match.dart';
import '../entities/gift_catalog_item.dart';

/// Calls on the LUVZY server. Every method throws `Failure` on error.
abstract class CallRepository {
  /// Server call settings. Cached for the session; [refresh] asks again.
  Future<CallConfig> config({bool refresh = false});

  Future<CallSession> create({
    required CallType type,
    required CallTarget target,
    required String idempotencyKey,
  });

  /// Picks an online host for a Random Call without placing a call. Pass
  /// [exclude] (profile keys already shown) to search, or [matchToken] to
  /// re-check one match.
  Future<RandomMatch> randomMatch({
    required CallType type,
    List<String> exclude = const [],
    String? matchToken,
  });

  /// The newest unexpired ringing call for the signed-in callee, if any.
  Future<CallRecord?> incoming();

  Future<CallRecord> get(int id);
  Future<CallSession> accept(int id);
  Future<CallRecord> reject(int id);
  Future<CallRecord> cancel(int id);
  Future<CallRecord> heartbeat(int id);
  Future<CallRecord> end(int id, {String reason = 'hangup'});

  /// The caller rates a finished, answered call (1-5 stars, optional
  /// comment). Returns the call as the server now reports it. The server
  /// answers 409 when the call was already rated or skipped and 422 with
  /// field errors for a refused comment.
  Future<CallRecord> rate(int id, {required int stars, String? comment});

  /// The caller skips rating a finished call.
  Future<CallRecord> skipRating(int id);

  /// The active gift catalog, in the server's order.
  Future<List<GiftCatalogItem>> giftCatalog();

  /// Sends the catalog gift [giftId] to the callee. [expectedCoins] is the
  /// price the member saw (the server answers 409 when it changed).
  /// [idempotencyKey] is reused only to retry the same attempt. Returns the
  /// call as the server now reports it.
  Future<CallRecord> sendGift(
    int id, {
    required int giftId,
    required int expectedCoins,
    required String idempotencyKey,
  });

  /// The callee asks the caller for the catalog gift [giftId].
  Future<CallRecord> requestGift(int id, {required int giftId});

  /// The caller accepts a request; the server charges the gift as asked.
  Future<CallRecord> acceptGiftRequest(
    int id,
    int requestId, {
    required String idempotencyKey,
  });

  /// The caller declines a request.
  Future<CallRecord> declineGiftRequest(int id, int requestId);

  /// The callee withdraws her own pending request.
  Future<CallRecord> cancelGiftRequest(int id, int requestId);

  /// Fresh media credentials before the current ones expire.
  Future<RtcCredentials> token(int id);

  Future<CallsPage> history({int page = 1});

  /// Hides a finished call from the member's history. The server refuses
  /// (409) while it is still live.
  Future<void> hide(int id);

  /// Removes the member's finished calls up to [upToId] (the highest call id
  /// the member has loaded) from their history, on every device. Calls still
  /// in progress stay. Returns the server's `cleared_through_id`.
  Future<int> clearHistory(int upToId);

  /// Fires when the server says calls changed (realtime `calls`) or after a
  /// socket reconnect.
  Stream<void> watchChanges();

  /// Whether the live connection is up now (slow safety polling then).
  bool get isLive;

  /// Call activity other screens react to.
  Stream<CallActivity> watchActivity();
  void reportActivity(CallActivity activity);

  /// Account type of the signed-in member (`boy`/`girl`), null when signed
  /// out.
  String? get memberRole;

  /// Remembers the signed-in member's account type; null forgets it and the
  /// cached settings.
  void updateSession(String? role);
}
