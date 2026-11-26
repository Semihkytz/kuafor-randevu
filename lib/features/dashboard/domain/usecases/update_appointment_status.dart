import '../../../appointment/domain/entities/appointment_entity.dart';
import '../repositories/i_dashboard_repository.dart';

class UpdateAppointmentStatusParams {
  const UpdateAppointmentStatusParams({
    required this.appointmentId,
    required this.status,
  });
  final String appointmentId;
  final AppointmentStatus status;
}

class UpdateAppointmentStatus {
  UpdateAppointmentStatus(this._repository);
  final IDashboardRepository _repository;

  Future<void> call(UpdateAppointmentStatusParams params) =>
      _repository.updateAppointmentStatus(
        appointmentId: params.appointmentId,
        status: params.status,
      );
}
