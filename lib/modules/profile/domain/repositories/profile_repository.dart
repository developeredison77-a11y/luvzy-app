import '../../../auth/domain/entities/communication_settings.dart';
import '../entities/my_profile.dart';
import '../entities/stale_communication_settings.dart';
import '../entities/profile_photo.dart';
import '../entities/profile_update.dart';

/// The member's own profile, presence and photo. Every method throws a
/// `Failure` when it fails.
abstract interface class ProfileRepository {
  /// `GET /home`: introduction, occupation, interests and presence.
  Future<ProfileDetails> details();

  /// `PATCH /home/profile`.
  Future<void> update(ProfileUpdate update);

  /// `PATCH /home/presence`. Returns the presence the server applied.
  Future<bool> setPresence(bool online);

  /// `PATCH /home/communication` (girls). Returns the settings the server
  /// saved. [expected] is what the app last loaded: when the server holds
  /// other values it writes nothing and this throws a
  /// [StaleCommunicationSettings].
  Future<CommunicationSettings> setCommunication(
    CommunicationSettings settings, {
    CommunicationSettings? expected,
  });

  /// `GET /home/profile/photo/status`.
  Future<ProfilePhotoStatus> photoStatus();

  /// `POST /home/profile/photo` (multipart). Answers approved (200) or
  /// pending review (202).
  Future<PhotoReview> uploadPhoto(ProfilePhotoFile file);

  /// Fires when the profile or presence may have changed (realtime
  /// `profile` / `presence`, or the live connection came back).
  Stream<void> watchChanges();

  /// Presence the server applied after each successful [setPresence] in
  /// this app, so every screen showing it stays in step without a socket.
  Stream<bool> watchPresence();

  /// Fires when the server set the host offline after missed calls (realtime
  /// `host_auto_offline`), so the app can tell her why.
  Stream<void> watchAutoOffline();
}
