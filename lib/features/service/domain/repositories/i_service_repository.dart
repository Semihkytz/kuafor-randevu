import '../entities/service_entity.dart';

abstract interface class IServiceRepository {
  Future<List<ServiceEntity>> getServices();
  Future<ServiceEntity?> getServiceById(String id);
}
