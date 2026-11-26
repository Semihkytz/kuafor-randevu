import '../entities/time_slot_entity.dart';
import '../repositories/i_appointment_repository.dart';

import '../../../service/domain/repositories/i_service_repository.dart';
import '../../../staff/domain/entities/staff_entity.dart';

class GetAvailableSlotsParams {
  const GetAvailableSlotsParams({
    required this.serviceId,
    required this.date,
    required this.master,
    this.apprentice,
  });

  final String serviceId;
  final DateTime date;
  final StaffEntity master;
  final StaffEntity? apprentice;
}

class GetAvailableSlots {
  GetAvailableSlots(this._appointmentRepository, this._serviceRepository);

  final IAppointmentRepository _appointmentRepository;
  final IServiceRepository _serviceRepository;

  Future<List<TimeSlotEntity>> call(GetAvailableSlotsParams params) async {
    final service = await _serviceRepository.getServiceById(params.serviceId);
    if (service == null) return [];

    return _appointmentRepository.getAvailableSlots(
      service: service,
      date: params.date,
      master: params.master,
      apprentice: params.apprentice,
    );
  }
}
