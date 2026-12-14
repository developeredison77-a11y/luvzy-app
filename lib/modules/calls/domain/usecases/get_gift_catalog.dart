import '../entities/gift_catalog_item.dart';
import '../repositories/call_repository.dart';

/// The active gifts the member can send or ask for, in the server's order.
class GetGiftCatalog {
  const GetGiftCatalog(this._repository);

  final CallRepository _repository;

  Future<List<GiftCatalogItem>> call() => _repository.giftCatalog();
}
