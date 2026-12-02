/// Rules of `POST /account/deletion` the form mirrors (backend
/// `RequestAccountDeletionRequest`); the server still checks them.
abstract final class AccountClosure {
  /// The word the member must type, exactly, to close the account.
  static const confirmationWord = 'DELETE';

  /// Longest `reason` the backend accepts.
  static const reasonMaxLength = 500;

  /// Whether [typed] confirms the closure.
  static bool confirms(String typed) => typed == confirmationWord;
}
