import '../entities/active_profile.dart';
import '../entities/explore.dart';
import '../entities/interaction.dart';
import '../entities/member_presence.dart';
import '../entities/member_profile.dart';
import '../entities/received_like.dart';

/// Discovery, explore, likes, matches and member profiles. Every method
/// throws a `Failure` when it fails.
abstract interface class DiscoveryRepository {
  /// `GET /home/explore` for [scope] with [filters].
  Future<MembersPage> explore({
    required ExploreScope scope,
    required ExploreFilters filters,
    required int page,
  });

  /// `GET /home/likes-received`: members who liked the viewer or showed
  /// interest in them, newest first.
  Future<ReceivedLikesPage> likesReceived({
    required int page,
    required int perPage,
    String query = '',
  });

  /// `GET /home/active-profiles`; [limit] caps the profiles (1..100) while
  /// the online count stays the full one.
  Future<ActiveProfiles> activeProfiles({int? limit});

  /// `GET /home/profiles/{id}`.
  Future<MemberDetail> memberDetail(int id);

  /// `PUT /home/interactions/{id}`. Returns the state the server applied.
  Future<bool> setInteraction(int id, InteractionType type, bool active);

  /// `PUT /home/active-profiles/{key}/like`.
  Future<bool> setActiveProfileLike(String key, bool active);

  /// Fires when a member list may have changed (realtime `home`, `explore`,
  /// `profiles`, `favorites`, `likes`, `presence`, or the live connection
  /// came back).
  ///
  /// With [excludePresenceOnly], a batch that only reports a member going
  /// online or offline (see [watchPresenceOnlyChanges]) is left out: the
  /// caller patches loaded rows from [watchPresence] instead.
  Stream<void> watchChanges({bool excludePresenceOnly = false});

  /// Fires only for batches that report nothing but a member's presence
  /// change (the live connection coming back is never one).
  Stream<void> watchPresenceOnlyChanges();

  /// Presence changes of listed members: batches of `{id, online}` pushed by
  /// the server, so loaded rows below page one update without a reload.
  Stream<List<MemberPresence>> watchPresence();
}
