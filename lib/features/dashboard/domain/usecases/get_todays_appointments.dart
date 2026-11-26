import '../../../appointment/domain/entities/appointment_entity.dart';
import '../repositories/i_dashboard_repository.dart';

class GetTodaysAppointments {
  GetTodaysAppointments(this._repository);
  final IDashboardRepository _repository;

  Future<List<AppointmentEntity>> call() => _repository.getTodaysAppointments();
  Stream<List<AppointmentEntity>> watch() => _repository.watchTodaysAppointments();
}
