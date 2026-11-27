import 'package:equatable/equatable.dart';

import 'catalog_item_entity.dart';

/// Panel formundan gelen katalog alanları. Sıra ve görünürlük ayrı yazılır.
class CatalogItemDraft extends Equatable {
  const CatalogItemDraft({
    required this.category,
    required this.title,
    this.description,
    this.imageUrl,
    this.price,
  });

  final CatalogCategory category;
  final String title;
  final String? description;
  final String? imageUrl;

  /// `null`: fiyat gösterilmez.
  final double? price;

  @override
  List<Object?> get props => [category, title, description, imageUrl, price];
}
