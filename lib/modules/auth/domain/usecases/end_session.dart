import '../../../safety/domain/repositories/safety_repository.dart';
import '../repositories/auth_repository.dart';

/// Ends the session locally after the server already closed it (for example
/// a deleted account), showing [notice] (the server's message) on the
/// welcome page. Also the safety module's [AccountClosedHandler].
class EndSession implements AccountClosedHandler {
  const EndSession(this._repository);

  final AuthRepository _repository;

  Future<void> call({String? notice}) => _repository.endSession(notice: notice);

  @override
  Future<void> accountClosed(String? serverMessage) =>
      call(notice: serverMessage);
}
