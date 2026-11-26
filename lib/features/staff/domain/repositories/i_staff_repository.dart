import '../entities/staff_entity.dart';

abstract interface class IStaffRepository {
  /// Aktif personel, kayıt sırasına göre.
  Future<List<StaffEntity>> getActiveStaff();

  /// Giriş yapmış Auth kullanıcısına bağlı personel kaydı (yoksa null).
  Future<StaffEntity?> getCurrentStaff();
}
