import '../repositories/developer_options_repository.dart';

/// Whether Developer Options are on. Throws when it cannot be read.
class GetDeveloperOptionsEnabled {
  const GetDeveloperOptionsEnabled(this._repository);

  final DeveloperOptionsRepository _repository;

  Future<bool> call() => _repository.isEnabled();
}
