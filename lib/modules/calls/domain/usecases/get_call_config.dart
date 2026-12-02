import '../entities/call_config.dart';
import '../repositories/call_repository.dart';

/// Server call settings; [refresh] skips the session cache.
class GetCallConfig {
  const GetCallConfig(this._repository);

  final CallRepository _repository;

  Future<CallConfig> call({bool refresh = false}) =>
      _repository.config(refresh: refresh);
}
