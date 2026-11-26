import '../entities/appointment_entity.dart';
import '../entities/time_slot_entity.dart';
import '../../../service/domain/entities/service_entity.dart';
import '../../../staff/domain/entities/staff_entity.dart';

class CreateAppointmentParams {
  const CreateAppointmentParams({
    required this.service,
    required this.slot,
    required this.customerName,
    this.customerPhone,
    this.notes,
    required this.master,
    this.apprentice,
  });

  final ServiceEntity service;
  final TimeSlotEntity slot;
  final String customerName;
  final String? customerPhone;
  final String? notes;
  final StaffEntity master;
  final StaffEntity? apprentice;
}

abstract interface class IAppointmentRepository {
  Future<List<TimeSlotEntity>> getAvailableSlots({
    required ServiceEntity service,
    required DateTime date,
    required StaffEntity master,
    StaffEntity? apprentice,
  });

  Future<AppointmentEntity> createAppointment(
    CreateAppointmentParams params,
  );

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
}
