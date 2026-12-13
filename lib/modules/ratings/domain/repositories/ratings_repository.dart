import '../entities/host_rating.dart';

/// The host's received call ratings. Every method throws `Failure` on error;
/// a member who is not a host gets a forbidden failure.
abstract class RatingsRepository {
  Future<RatingsPage> ratings({int page = 1});

  /// Fires when the server says earnings changed (a rating arrives with one)
  /// or after a socket reconnect.
  Stream<void> watchChanges();
}
