import '../entities/spotlight_quote.dart';
import '../repositories/spotlight_repository.dart';

/// The server's price for [dates] (sorted, no duplicates).
class QuoteSpotlight {
  const QuoteSpotlight(this._repository);

  final SpotlightRepository _repository;

  Future<SpotlightQuote> call(List<String> dates) => _repository.quote(dates);
}
