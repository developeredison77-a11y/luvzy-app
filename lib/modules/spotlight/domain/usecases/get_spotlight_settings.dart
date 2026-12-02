import '../entities/spotlight_settings.dart';
import '../repositories/spotlight_repository.dart';

/// The Spotlight rules and prices.
class GetSpotlightSettings {
  const GetSpotlightSettings(this._repository);

  final SpotlightRepository _repository;

  Future<SpotlightSettings> call() => _repository.settings();
}
