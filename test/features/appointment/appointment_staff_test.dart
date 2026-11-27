import 'package:flutter_test/flutter_test.dart';
import 'package:kuafor_app/core/constants/app_strings.dart';
import 'package:kuafor_app/features/appointment/domain/entities/time_slot_entity.dart';
import 'package:kuafor_app/features/appointment/domain/repositories/i_appointment_repository.dart';
import 'package:kuafor_app/features/appointment/domain/usecases/create_appointment.dart';
import 'package:kuafor_app/features/appointment/domain/usecases/get_available_slots.dart';
import 'package:kuafor_app/features/appointment/presentation/bloc/appointment_bloc.dart';
import 'package:kuafor_app/features/service/domain/entities/service_entity.dart';
import 'package:kuafor_app/features/staff/domain/entities/staff_entity.dart';
import 'package:kuafor_app/features/staff/domain/repositories/i_staff_repository.dart';
import 'package:kuafor_app/features/staff/domain/services/booking_staff.dart';
import 'package:mocktail/mocktail.dart';

class _MockAppointments extends Mock implements IAppointmentRepository {}

class _MockStaff extends Mock implements IStaffRepository {}

StaffEntity _staff(String id, StaffRole role, {bool isActive = true}) =>
    StaffEntity(
      id: id, name: id, role: role, isActive: isActive,
      workingStart: '09:00', workingEnd: '20:00',
    );

void main() {
  // En eski kayıt önce.
  final byAge = [
    _staff('eski-pasif', StaffRole.master, isActive: false),
    _staff('usta-1', StaffRole.master),
    _staff('cirak-1', StaffRole.apprentice),
    _staff('usta-2', StaffRole.master),
    _staff('cirak-2', StaffRole.apprentice),
  ];

  group('BookingStaff', () {
    test('rol başına en eski aktif kaydı seçer', () {
      final booking = BookingStaff.from(byAge);

      expect(booking.master?.id, 'usta-1');
      expect(booking.apprentice?.id, 'cirak-1');
      expect(booking.includes('usta-1'), isTrue);
      expect(booking.includes('usta-2'), isFalse);
      expect(booking.includes('eski-pasif'), isFalse);
    });

    test('rolde aktif kişi yoksa boş kalır', () {
      final booking = BookingStaff.from([_staff('c', StaffRole.apprentice)]);

      expect(booking.master, isNull);
      expect(booking.apprentice?.id, 'c');
    });
  });

  group('AppointmentBloc personel seçimi', () {
    const service = ServiceEntity(
      id: 's', name: 'Birleşik', price: 1, durationMinutes: 45,
      assignedRole: ServiceRole.both, apprenticeDurationMinutes: 15,
    );
    final date = DateTime(2030, 1, 7);

    late _MockAppointments appointments;
    late _MockStaff staffRepo;
    late AppointmentBloc bloc;

    setUpAll(() {
      registerFallbackValue(service);
      registerFallbackValue(date);
      registerFallbackValue(_staff('x', StaffRole.master));
    });

    setUp(() {
      appointments = _MockAppointments();
      staffRepo = _MockStaff();
      when(() => appointments.getAvailableSlots(
            service: any(named: 'service'),
            date: any(named: 'date'),
            master: any(named: 'master'),
            apprentice: any(named: 'apprentice'),
          )).thenAnswer((_) async => <TimeSlotEntity>[]);
      bloc = AppointmentBloc(
        GetAvailableSlots(appointments),
        CreateAppointment(appointments),
        staffRepo,
        salonId: 'salon-1',
      );
    });

    tearDown(() => bloc.close());

    Future<void> pickDate() async {
      bloc.add(const ServiceSelected(service));
      bloc.add(DateSelected(date));
      await Future<void>.delayed(Duration.zero);
    }

    test('saatler en eski usta ve çırak için istenir', () async {
      when(() => staffRepo.getActiveStaff('salon-1'))
          .thenAnswer((_) async => byAge);

      await pickDate();

      final captured = verify(() => appointments.getAvailableSlots(
            service: any(named: 'service'),
            date: any(named: 'date'),
            master: captureAny(named: 'master'),
            apprentice: captureAny(named: 'apprentice'),
          )).captured;
      expect(captured.map((s) => (s as StaffEntity).id),
          ['usta-1', 'cirak-1']);
    });

    test('aktif usta yoksa bildirir', () async {
      when(() => staffRepo.getActiveStaff('salon-1'))
          .thenAnswer((_) async => []);

      await pickDate();

      expect(
        (bloc.state as AppointmentInProgress).errorMessage,
        AppStrings.noStaffAvailable,
      );
    });
  });
}
