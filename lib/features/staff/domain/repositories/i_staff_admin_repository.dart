import '../entities/staff_draft.dart';
import '../entities/staff_entity.dart';

/// Yönetim paneli personel işlemleri. Müşteri arayüzünden ([IStaffRepository])
/// ayrı: telefon sütununu da okur.
///
/// Yetkiyi veritabanı verir (`is_admin()`, 005). Hata durumunda [Failure]
/// fırlatılır; hiçbir satırı değiştirmeyen yazma da hatadır.
///
/// Silme yok: randevu dilimleri personele bağlı, personel pasife alınır.
abstract interface class IStaffAdminRepository {
  /// Pasifler dahil, kayıt sırasına göre (en eski önce).
  Future<List<StaffEntity>> getAllStaff();

  Future<void> createStaff(StaffDraft draft);

  Future<void> updateStaff(String id, StaffDraft draft);

  Future<void> setActive(String id, {required bool isActive});

  /// Bu personelin dilimi olan, ileri tarihli, bekleyen veya onaylı randevu
  /// sayısı.
  Future<int> countUpcomingAppointments(String staffId);
}
