import '../entities/service_entity.dart';
import '../repositories/i_service_repository.dart';

class GetServices {
  GetServices(this._repository);
  final IServiceRepository _repository;

  Future<List<ServiceEntity>> call(String salonId) =>
      _repository.getServices(salonId);
}
