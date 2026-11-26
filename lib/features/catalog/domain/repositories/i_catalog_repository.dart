import '../entities/catalog_item_entity.dart';

abstract interface class ICatalogRepository {
  Future<List<CatalogItemEntity>> getCatalogItems({CatalogCategory? category});
}
