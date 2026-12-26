import '../entities/call_record.dart';
import '../entities/random_match.dart';
import '../repositories/call_repository.dart';

/// Asks the server for an online host to call at random (`POST
/// /calls/random-match`), skipping the hosts in [exclude] (the profile keys
/// the member was already shown). Creates no call and charges nothing.
class FindRandomMatch {
  const FindRandomMatch(this._repository);

  final CallRepository _repository;

  Future<RandomMatch> call({
    required CallType type,
    List<String> exclude = const [],
  }) => _repository.randomMatch(type: type, exclude: exclude);
}
