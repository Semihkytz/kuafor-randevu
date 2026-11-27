import '../entities/catalog_item_draft.dart';
import '../entities/catalog_item_entity.dart';

/// Yönetim paneli işlemleri. Müşteri arayüzünden ([ICatalogRepository]) ayrı.
///
/// Yetkiyi veritabanı verir (`is_admin()`, 005). Hata durumunda [Failure]
/// fırlatılır; hiçbir satırı değiştirmeyen yazma da hatadır.
abstract interface class ICatalogAdminRepository {
  /// Gizliler dahil, müşteriye gösterilen sırayla.
  Future<List<CatalogItemEntity>> getAllItems();

  Future<void> createItem(CatalogItemDraft draft, {required int displayOrder});

  /// [displayOrder] yalnızca kayıt başka kategoriye taşınırken verilir.
  Future<void> updateItem(
    String id,
    CatalogItemDraft draft, {
    int? displayOrder,
  });

  Future<void> setVisible(String id, {required bool isVisible});

  Future<void> setDisplayOrder(String id, int displayOrder);

  /// Kaydı kalıcı olarak siler. Görseli `catalog-images` içindeyse ve başka
  /// kayıt kullanmıyorsa dosyayı da siler.
  ///
  /// `false`: kayıt silindi ama dosya temizlenemedi.
  Future<bool> deleteItem(String id);
}
