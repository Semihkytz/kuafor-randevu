import '../entities/service_entity.dart';

abstract interface class IServiceRepository {
  /// Salonun müşteriye açık (aktif) hizmetleri, sıra numarasına göre.
  Future<List<ServiceEntity>> getServices(String salonId);
}
