import 'package:equatable/equatable.dart';

enum CatalogCategory { classic, fade, beard, special, product }

extension CatalogCategoryX on CatalogCategory {
  String get label {
    switch (this) {
      case CatalogCategory.classic: return 'Klasik';
      case CatalogCategory.fade: return 'Fade';
      case CatalogCategory.beard: return 'Sakal';
      case CatalogCategory.special: return 'Özel';
      case CatalogCategory.product: return 'Ürünler';
    }
  }

  static CatalogCategory fromString(String value) {
    switch (value) {
      case 'fade': return CatalogCategory.fade;
      case 'beard': return CatalogCategory.beard;
      case 'special': return CatalogCategory.special;
      case 'product': return CatalogCategory.product;
      default: return CatalogCategory.classic;
    }
  }
}

class CatalogItemEntity extends Equatable {
  const CatalogItemEntity({
    required this.id,
    required this.category,
    required this.title,
    this.description,
    this.imageUrl,
    this.price,
    this.isVisible = true,
    this.displayOrder = 0,
  });

  final String id;
  final CatalogCategory category;
  final String title;
  final String? description;
  final String? imageUrl;
  final double? price;
  final bool isVisible;
  final int displayOrder;

  String? get formattedPrice =>
      price != null ? '${price!.toStringAsFixed(0)} ₺' : null;

  bool get hasImage => imageUrl != null && imageUrl!.isNotEmpty;

  @override
  List<Object?> get props => [
    id, category, title, description, imageUrl, price, isVisible, displayOrder,
  ];
}
