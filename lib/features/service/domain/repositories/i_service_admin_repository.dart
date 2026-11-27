import '../entities/service_draft.dart';
import '../entities/service_entity.dart';

/// Yönetim paneli işlemleri. Müşteri arayüzünden ([IServiceRepository]) ayrı.
///
/// Yetkiyi veritabanı verir (`is_admin()`, 005). Hata durumunda [Failure]
/// fırlatılır; hiçbir satırı değiştirmeyen yazma da hatadır.
///
/// Silme yok: randevular hizmete bağlı, hizmet pasife alınır.
abstract interface class IServiceAdminRepository {
  /// Pasifler dahil, müşteriye gösterilen sırayla.
  Future<List<ServiceEntity>> getAllServices();

  Future<void> createService(ServiceDraft draft, {required int displayOrder});

  Future<void> updateService(String id, ServiceDraft draft);

  Future<void> setActive(String id, {required bool isActive});

  Future<void> setDisplayOrder(String id, int displayOrder);
}
