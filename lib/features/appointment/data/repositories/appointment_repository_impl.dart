import '../../domain/entities/appointment_entity.dart';
import '../../domain/entities/time_slot_entity.dart';
import '../../domain/repositories/i_appointment_repository.dart';
import '../../domain/services/slot_calculator.dart';
import '../../../service/domain/entities/service_entity.dart';
import '../../../staff/domain/entities/staff_entity.dart';
import '../datasources/appointment_datasource.dart';


class AppointmentRepositoryImpl implements IAppointmentRepository {
  AppointmentRepositoryImpl(this._dataSource);
  final AppointmentDataSource _dataSource;

  final SlotCalculator _calculator = SlotCalculator();

  @override
  Future<List<TimeSlotEntity>> getAvailableSlots({
    required ServiceEntity service,
    required DateTime date,
    required StaffEntity master,
    StaffEntity? apprentice,
  }) async {
    // Fetch occupied (appointments + blocks) and break ranges in parallel
    final results = await Future.wait([
      _dataSource.getOccupiedRanges(staffId: master.id, date: date),
      _dataSource.getBreakRanges(staffId: master.id, date: date),
      if (apprentice != null) ...[
        _dataSource.getOccupiedRanges(staffId: apprentice.id, date: date),
        _dataSource.getBreakRanges(staffId: apprentice.id, date: date),
      ],
    ]);

    final masterOccupied = results[0];
    final masterBreaks = results[1];

    List<OccupiedRange> apprenticeOccupied = [];
    List<OccupiedRange> apprenticeBreaks = [];
    if (apprentice != null && results.length >= 4) {
      apprenticeOccupied = results[2];
      apprenticeBreaks = results[3];
    }

    return _calculator.calculate(
      service: service,
      date: date,
      master: master,
      masterOccupied: masterOccupied,
      masterBreaks: masterBreaks,
      apprentice: apprentice,
      apprenticeOccupied: apprenticeOccupied,
      apprenticeBreaks: apprenticeBreaks,
    );
  }

  @override
  Future<AppointmentEntity> createAppointment(
    CreateAppointmentParams params,
  ) async {
    final appointmentData = {
      'service_id': params.service.id,
      'customer_name': params.customerName,
      'customer_phone': params.customerPhone,
      'notes': params.notes,
    };

    final segments = <Map<String, dynamic>>[];
    final slot = params.slot;
    final service = params.service;

    if (service.assignedRole == ServiceRole.both && slot.masterStartTime != null) {
      // Apprentice segment
      segments.add({
        'staff_id': params.apprentice!.id,
        'starts_at': slot.startTime.toUtc().toIso8601String(),
        'ends_at': slot.masterStartTime!.toUtc().toIso8601String(),
      });
      // Master segment
      segments.add({
        'staff_id': params.master.id,
        'starts_at': slot.masterStartTime!.toUtc().toIso8601String(),
        'ends_at': slot.endTime.toUtc().toIso8601String(),
      });
    } else if (service.assignedRole == ServiceRole.apprentice &&
        params.apprentice != null) {
      segments.add({
        'staff_id': params.apprentice!.id,
        'starts_at': slot.startTime.toUtc().toIso8601String(),
        'ends_at': slot.endTime.toUtc().toIso8601String(),
      });
    } else {
      // Master only
      segments.add({
        'staff_id': params.master.id,
        'starts_at': slot.startTime.toUtc().toIso8601String(),
        'ends_at': slot.endTime.toUtc().toIso8601String(),
      });
    }

    return _dataSource.insertAppointment(appointmentData, segments);
  }

  @override
  Future<List<AppointmentEntity>> getTodaysAppointments() async {
    return _dataSource.fetchTodaysAppointments();
  }

  @override
  Future<void> updateAppointmentStatus({
    required String appointmentId,
    required AppointmentStatus status,
  }) async {
    await _dataSource.updateStatus(appointmentId, status.name);
  }

  @override
  Future<void> blockSlot({
    required String staffId,
    required DateTime startsAt,
    required DateTime endsAt,
    String? reason,
  }) async {
    await _dataSource.insertBlockedSlot({
      'staff_id': staffId,
      'starts_at': startsAt.toUtc().toIso8601String(),
      'ends_at': endsAt.toUtc().toIso8601String(),
      'reason': reason ?? 'Manuel blok',
    });
  }
}
