import '../entities/salon_entity.dart';

abstract interface class ISalonRepository {
  /// Yayındaki salonlar. [near] verilirse en yakın önce, yoksa ada göre.
  /// [search] ad, il veya ilçede aranır.
  Future<List<SalonEntity>> findSalons({GeoPoint? near, String? search});

  /// Yayındaki salon; bulunamazsa null.
  Future<SalonEntity?> getSalon(String slug);
}
