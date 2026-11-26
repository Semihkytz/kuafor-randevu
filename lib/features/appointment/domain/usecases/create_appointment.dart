import '../entities/appointment_entity.dart';
import '../repositories/i_appointment_repository.dart';

class CreateAppointment {
  CreateAppointment(this._repository);
  final IAppointmentRepository _repository;

  Future<AppointmentEntity> call(CreateAppointmentParams params) =>
      _repository.createAppointment(params);
}
