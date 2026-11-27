import '../entities/time_slot_entity.dart';
import '../repositories/i_appointment_repository.dart';

import '../../../service/domain/entities/service_entity.dart';
import '../../../staff/domain/entities/staff_entity.dart';

class GetAvailableSlotsParams {
  const GetAvailableSlotsParams({
    required this.service,
    required this.date,
    required this.master,
    this.apprentice,
  });

  final ServiceEntity service;
  final DateTime date;
  final StaffEntity master;
  final StaffEntity? apprentice;
}

class GetAvailableSlots {
  GetAvailableSlots(this._appointmentRepository);

  final IAppointmentRepository _appointmentRepository;

  Future<List<TimeSlotEntity>> call(GetAvailableSlotsParams params) =>
      _appointmentRepository.getAvailableSlots(
        service: params.service,
        date: params.date,
        master: params.master,
        apprentice: params.apprentice,
      );
}
