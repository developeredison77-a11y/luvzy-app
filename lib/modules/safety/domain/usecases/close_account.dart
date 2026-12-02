import '../repositories/safety_repository.dart';

/// Closes the signed-in member's account, drops the local token and tells
/// the [AccountClosedHandler] (when one is registered) so the session ends.
/// Returns the server's confirmation message, if any.
class CloseAccount {
  const CloseAccount(this._repository, {AccountClosedHandler? onClosed})
    : _onClosed = onClosed;

  final SafetyRepository _repository;
  final AccountClosedHandler? _onClosed;

  Future<String?> call({String reason = ''}) async {
    final message = await _repository.closeAccount(reason: reason);
    try {
      await _onClosed?.accountClosed(message);
    } on Object {
      // The account is closed and the token gone either way.
    }
    return message;
  }
}
