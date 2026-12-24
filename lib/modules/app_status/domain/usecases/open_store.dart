import '../repositories/app_status_repository.dart';

/// Opens a Play Store link; false when it could not be opened.
class OpenStore {
  const OpenStore(this._repository);

  final AppStatusRepository _repository;

  Future<bool> call(String url) => _repository.openStore(url);
}
