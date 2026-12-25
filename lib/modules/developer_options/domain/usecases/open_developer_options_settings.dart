import '../repositories/developer_options_repository.dart';

/// Opens the Developer Options settings; false when nothing opened.
class OpenDeveloperOptionsSettings {
  const OpenDeveloperOptionsSettings(this._repository);

  final DeveloperOptionsRepository _repository;

  Future<bool> call() => _repository.openSettings();
}
