import '../entities/call_activity.dart';
import '../entities/call_config.dart';
import '../entities/call_record.dart';
import '../entities/call_target.dart';
import '../entities/callable_profile.dart';

/// Calls on the LUVZY server. Every method throws `Failure` on error.
abstract class CallRepository {
  /// Server call settings. Cached for the session; [refresh] asks again.
  Future<CallConfig> config({bool refresh = false});

  Future<CallSession> create({
    required CallType type,
    required CallTarget target,
    required String idempotencyKey,
  });

  /// The newest unexpired ringing call for the signed-in callee, if any.
  Future<CallRecord?> incoming();

  Future<CallRecord> get(int id);
  Future<CallSession> accept(int id);
  Future<CallRecord> reject(int id);
  Future<CallRecord> cancel(int id);
  Future<CallRecord> heartbeat(int id);
  Future<CallRecord> end(int id, {String reason = 'hangup'});

  /// Fresh media credentials before the current ones expire.
  Future<RtcCredentials> token(int id);

  Future<CallsPage> history({int page = 1});

  /// Hides a finished call from the member's history. The server refuses
  /// (409) while it is still live.
  Future<void> hide(int id);

  /// Hosts online and callable now, merged across the video and audio lists.
  Future<List<CallableProfile>> callableProfiles();

  /// Fires when the server says calls changed (realtime `calls`) or after a
  /// socket reconnect.
  Stream<void> watchChanges();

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
