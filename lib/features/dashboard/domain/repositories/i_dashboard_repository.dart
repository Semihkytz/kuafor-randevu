import '../../../appointment/domain/entities/appointment_entity.dart';

abstract interface class IDashboardRepository {
  Future<List<AppointmentEntity>> getTodaysAppointments();

  Future<void> updateAppointmentStatus({
    required String appointmentId,
    required AppointmentStatus status,
  });

  Future<void> blockSlot({
    required String staffId,
    required DateTime startsAt,
    required DateTime endsAt,
    String? reason,
  });

  Stream<List<AppointmentEntity>> watchTodaysAppointments();
}
