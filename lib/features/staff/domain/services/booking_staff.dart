import '../entities/staff_entity.dart';

/// Randevu akışının kullandığı personel: kayıt sırasına göre ilk aktif usta ve
/// ilk aktif çırak (müşteriye usta seçtirme ayrı bir özellik).
///
/// Randevu ekranı ve yönetim paneli aynı kuralı buradan okur.
class BookingStaff {
  const BookingStaff({this.master, this.apprentice});

  /// [staffByAge] en eski kayıt önce olacak şekilde sıralı olmalı.
  factory BookingStaff.from(List<StaffEntity> staffByAge) {
    StaffEntity? first(StaffRole role) => staffByAge
        .where((s) => s.isActive && s.role == role)
        .firstOrNull;

    return BookingStaff(
      master: first(StaffRole.master),
      apprentice: first(StaffRole.apprentice),
    );
  }

  final StaffEntity? master;
  final StaffEntity? apprentice;

  /// Bu kişi şu an randevu alıyor mu?
  bool includes(String staffId) =>
      master?.id == staffId || apprentice?.id == staffId;
}
