import '../../domain/repositories/developer_options_repository.dart';
import '../datasources/developer_options_platform.dart';

class DeveloperOptionsRepositoryImpl implements DeveloperOptionsRepository {
  const DeveloperOptionsRepositoryImpl(this._platform);

  final DeveloperOptionsPlatform _platform;

  @override
  Future<bool> isEnabled() => _platform.isEnabled();

  @override
  Stream<bool> watch() => _platform.changes;

  @override
  Future<bool> openSettings() => _platform.openSettings();

  @override
  Future<void> closeApp() => _platform.closeApp();
}
