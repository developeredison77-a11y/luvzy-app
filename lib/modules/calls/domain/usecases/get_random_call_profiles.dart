import '../entities/callable_profile.dart';
import '../repositories/call_repository.dart';

/// Hosts online and callable now (video and audio lists merged).
class GetRandomCallProfiles {
  const GetRandomCallProfiles(this._repository);

  final CallRepository _repository;

  Future<List<CallableProfile>> call() => _repository.callableProfiles();
}
