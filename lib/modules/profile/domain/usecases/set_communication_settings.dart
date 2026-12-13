import '../../../auth/domain/entities/communication_settings.dart';
import '../repositories/profile_repository.dart';

/// Sets how boys may reach a girl (`PATCH /home/communication`). Returns the
/// settings the server saved.
class SetCommunicationSettings {
  const SetCommunicationSettings(this._repository);

  final ProfileRepository _repository;

  Future<CommunicationSettings> call(
    CommunicationSettings settings, {
    CommunicationSettings? expected,
  }) => _repository.setCommunication(settings, expected: expected);
}
