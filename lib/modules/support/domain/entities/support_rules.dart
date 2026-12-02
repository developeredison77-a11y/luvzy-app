/// Why a contact form field is not accepted.
enum SupportFieldIssue { required, tooShort, tooLong }

/// The contact form's problems; null fields are fine.
class SupportFormIssues {
  const SupportFormIssues({this.subject, this.message});

  final SupportFieldIssue? subject;
  final SupportFieldIssue? message;

  bool get isValid => subject == null && message == null;
}

/// The server's contact-request rules (`CreateSupportRequestRequest`,
/// `SupportChatService`), mirrored so the form can explain them before
/// sending, as the website does. The server still checks them.
abstract final class SupportRules {
  static const subjectMin = 3;
  static const subjectMax = 120;
  static const messageMin = 10;
  static const messageMax = 2000;

  /// A request reference: `SR-` and 8 characters (the server's
  /// `SupportConversation::REFERENCE_PATTERN`).
  static final _reference = RegExp(r'^SR-[2-9A-HJKMNP-Z]{8}$');

  static bool isReference(String value) => _reference.hasMatch(value);

  /// The subject as the server stores it: one line, spaces collapsed.
  static String cleanSubject(String subject) =>
      subject.replaceAll(RegExp(r'\s+'), ' ').trim();

  static SupportFormIssues validate(String subject, String message) {
    final s = cleanSubject(subject).runes.length;
    final m = message.trim().runes.length;
    return SupportFormIssues(
      subject: _issue(s, subjectMin, subjectMax),
      message: _issue(m, messageMin, messageMax),
    );
  }

  static SupportFieldIssue? _issue(int length, int min, int max) {
    if (length == 0) return SupportFieldIssue.required;
    if (length < min) return SupportFieldIssue.tooShort;
    if (length > max) return SupportFieldIssue.tooLong;
    return null;
  }
}
