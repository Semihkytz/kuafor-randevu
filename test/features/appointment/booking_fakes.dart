import 'package:kuafor_app/features/appointment/domain/entities/appointment_entity.dart';
import 'package:kuafor_app/features/appointment/domain/entities/time_slot_entity.dart';
import 'package:kuafor_app/features/appointment/domain/repositories/i_appointment_repository.dart';
import 'package:kuafor_app/features/appointment/domain/usecases/create_appointment.dart';
import 'package:kuafor_app/features/appointment/domain/usecases/get_available_slots.dart';
import 'package:kuafor_app/features/appointment/presentation/bloc/appointment_bloc.dart';
import 'package:kuafor_app/features/service/domain/entities/service_entity.dart';
import 'package:kuafor_app/features/service/domain/repositories/i_service_repository.dart';
import 'package:kuafor_app/features/staff/domain/entities/staff_entity.dart';
import 'package:kuafor_app/features/staff/domain/repositories/i_staff_repository.dart';

const service = ServiceEntity(
  id: 's', name: 'Saç Kesimi', price: 150, durationMinutes: 30,
  assignedRole: ServiceRole.master,
);

const master = StaffEntity(
  id: 'usta', name: 'Usta', role: StaffRole.master, isActive: true,
  workingStart: '09:00', workingEnd: '20:00',
);

final slot = TimeSlotEntity(
  startTime: DateTime(2030, 1, 7, 10),
  endTime: DateTime(2030, 1, 7, 10, 30),
  status: SlotStatus.available,
);

class FakeAppointments implements IAppointmentRepository {
  List<TimeSlotEntity> slots = [slot];
  Object? slotsError;
  Object? createError;

  /// Verilirse randevu oluşturma bu tamamlanana kadar bekler.
  Future<void>? createGate;
  int slotRequests = 0;
  final created = <CreateAppointmentParams>[];

  @override
  Future<List<TimeSlotEntity>> getAvailableSlots({
    required ServiceEntity service,
    required DateTime date,
    required StaffEntity master,
    StaffEntity? apprentice,
  }) async {
    slotRequests++;
    final error = slotsError;
    if (error != null) throw error;
    return slots;
  }

  @override
  Future<AppointmentEntity> createAppointment(
    CreateAppointmentParams params,
  ) async {
    created.add(params);
    await createGate;
    final error = createError;
    if (error != null) throw error;
    return AppointmentEntity(
      id: 'r', serviceId: params.service.id, serviceName: params.service.name,
      customerName: params.customerName, status: AppointmentStatus.pending,
      totalPrice: params.service.price, segments: const [],
      createdAt: params.slot.startTime,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeStaff implements IStaffRepository {
  List<StaffEntity> staff = [master];
  final requestedSalons = <String>[];

  @override
  Future<List<StaffEntity>> getActiveStaff(String salonId) async {
    requestedSalons.add(salonId);
    return staff;
  }

  @override
  Future<StaffEntity?> getCurrentStaff() async => null;
}

class FakeServices implements IServiceRepository {
  List<ServiceEntity> services = [service];
  Object? error;

  @override
  Future<List<ServiceEntity>> getServices(String salonId) async {
    final failure = error;
    if (failure != null) throw failure;
    return services;
  }
}

AppointmentBloc buildBloc(
  FakeAppointments appointments,
  FakeStaff staff, {
  String? styleName,
  DateTime? initialDate,
}) =>
    AppointmentBloc(
      GetAvailableSlots(appointments),
      CreateAppointment(appointments),
      staff,
      salonId: 'salon-1',
      styleName: styleName,
      initialDate: initialDate,
    );
