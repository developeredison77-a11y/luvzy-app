import '../entities/faq.dart';
import '../entities/support_request.dart';

/// Help & FAQ and the member's contact requests. Throws `Failure`.
abstract interface class SupportRepository {
  /// The public FAQ document.
  Future<FaqDocument> faq();

  /// The member's requests, latest activity first.
  Future<List<SupportRequestSummary>> requests();

  Future<SupportThread> create({
    required SupportTopic topic,
    required String subject,
    required String message,
  });

  Future<SupportThread> thread(String reference);

  Future<SupportMessage> send(String reference, String body);

  /// Marks the team's replies as read.
  Future<void> markRead(String reference);

  /// Fires when requests may have changed (realtime `support`).
  Stream<void> watchChanges();

  /// Whether live updates are connected (polling is needed otherwise).
  bool get isLive;
}
