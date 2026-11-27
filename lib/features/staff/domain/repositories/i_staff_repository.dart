import '../entities/staff_entity.dart';

abstract interface class IStaffRepository {
  /// Salonun aktif personeli, kayıt sırasına göre.
  Future<List<StaffEntity>> getActiveStaff(String salonId);

  /// Giriş yapmış Auth kullanıcısına bağlı personel kaydı (yoksa null).
  Future<StaffEntity?> getCurrentStaff();
}
