import '../entities/catalog_item_entity.dart';

abstract interface class ICatalogRepository {
  /// Salonun görünür katalog kayıtları, sıra numarasına göre.
  Future<List<CatalogItemEntity>> getCatalogItems(String salonId);
}
