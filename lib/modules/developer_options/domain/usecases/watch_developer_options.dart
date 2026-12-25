import '../repositories/developer_options_repository.dart';

/// The new Developer Options value whenever the switch flips.
class WatchDeveloperOptions {
  const WatchDeveloperOptions(this._repository);

  final DeveloperOptionsRepository _repository;

  Stream<bool> call() => _repository.watch();
}
