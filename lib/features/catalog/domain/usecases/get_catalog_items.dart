import '../entities/catalog_item_entity.dart';
import '../repositories/i_catalog_repository.dart';

class GetCatalogItems {
  GetCatalogItems(this._repository);
  final ICatalogRepository _repository;

  Future<List<CatalogItemEntity>> call({CatalogCategory? category}) =>
      _repository.getCatalogItems(category: category);
}
