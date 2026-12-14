import 'package:equatable/equatable.dart';

/// One gift of the shared catalog. The server owns the list and every price.
class GiftCatalogItem extends Equatable {
  const GiftCatalogItem({
    required this.id,
    required this.code,
    required this.name,
    required this.coinPrice,
    this.imageUrl,
  });

  final int id;
  final String code;
  final String name;
  final int coinPrice;

  /// Public picture; null while the gift has none.
  final String? imageUrl;

  @override
  List<Object?> get props => [id, code, name, coinPrice, imageUrl];
}
