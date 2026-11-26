import '../../domain/entities/catalog_item_entity.dart';

class CatalogItemModel extends CatalogItemEntity {
  const CatalogItemModel({
    required super.id,
    required super.category,
    required super.title,
    super.description,
    super.imageUrl,
    super.price,
    super.isVisible,
    super.displayOrder,
  });

  factory CatalogItemModel.fromJson(Map<String, dynamic> json) {
    return CatalogItemModel(
      id: json['id'] as String,
      category: CatalogCategoryX.fromString(json['category'] as String),
      title: json['title'] as String,
      description: json['description'] as String?,
      imageUrl: json['image_url'] as String?,
      price: json['price'] != null ? (json['price'] as num).toDouble() : null,
      isVisible: json['is_visible'] as bool? ?? true,
      displayOrder: json['display_order'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'category': category.name,
    'title': title,
    'description': description,
    'image_url': imageUrl,
    'price': price,
    'is_visible': isVisible,
    'display_order': displayOrder,
  };
}
