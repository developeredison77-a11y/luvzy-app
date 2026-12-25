import '../repositories/developer_options_repository.dart';

/// Closes the app.
class CloseApp {
  const CloseApp(this._repository);

  final DeveloperOptionsRepository _repository;

  Future<void> call() => _repository.closeApp();
}
