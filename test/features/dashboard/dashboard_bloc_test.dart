import 'package:flutter_test/flutter_test.dart';
import 'package:kuafor_app/core/constants/app_strings.dart';
import 'package:kuafor_app/features/appointment/domain/entities/appointment_entity.dart';
import 'package:kuafor_app/features/dashboard/domain/repositories/i_dashboard_repository.dart';
import 'package:kuafor_app/features/dashboard/domain/usecases/block_slot.dart';
import 'package:kuafor_app/features/dashboard/domain/usecases/get_todays_appointments.dart';
import 'package:kuafor_app/features/dashboard/domain/usecases/update_appointment_status.dart';
import 'package:kuafor_app/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:kuafor_app/features/staff/domain/entities/staff_entity.dart';
import 'package:kuafor_app/features/staff/domain/repositories/i_staff_repository.dart';
import 'package:mocktail/mocktail.dart';

class _MockDashboardRepo extends Mock implements IDashboardRepository {}

class _MockStaffRepo extends Mock implements IStaffRepository {}

void main() {
  late _MockDashboardRepo repo;
  late _MockStaffRepo staffRepo;

  const staff = StaffEntity(
    id: 'staff-1', name: 'Usta', role: StaffRole.master,
    workingStart: '09:00', workingEnd: '20:00',
  );

  DashboardBloc build() => DashboardBloc(
        GetTodaysAppointments(repo),
        UpdateAppointmentStatus(repo),
        BlockSlot(repo),
        staffRepo,
      );

  setUpAll(() => registerFallbackValue(AppointmentStatus.pending));

  setUp(() {
    repo = _MockDashboardRepo();
    staffRepo = _MockStaffRepo();
    when(() => repo.getTodaysAppointments()).thenAnswer((_) async => []);
    when(() => repo.watchTodaysAppointments())
        .thenAnswer((_) => const Stream.empty());
  });

  test('personel kaydı olmayan hesap için hata gösterir', () async {
    when(() => staffRepo.getCurrentStaff()).thenAnswer((_) async => null);
    final bloc = build()..add(const DashboardLoaded());

    await expectLater(
      bloc.stream,
      emitsInOrder([
        const DashboardLoading(),
        const DashboardError(AppStrings.notAuthorized),
      ]),
    );
    verifyNever(() => repo.getTodaysAppointments());
    await bloc.close();
  });

  test('giriş yapan personelle veriyi yükler', () async {
    when(() => staffRepo.getCurrentStaff()).thenAnswer((_) async => staff);
    final bloc = build()..add(const DashboardLoaded());

    await expectLater(
      bloc.stream,
      emitsInOrder([
        const DashboardLoading(),
        const DashboardData([], staff: staff),
      ]),
    );
    await bloc.close();
  });

  test('tekrar yükleme yeni canlı abonelik açmaz', () async {
    when(() => staffRepo.getCurrentStaff()).thenAnswer((_) async => staff);
    final bloc = build()..add(const DashboardLoaded());
    await bloc.stream.firstWhere((s) => s is DashboardData);

    bloc.add(const DashboardLoaded());
    await bloc.stream.firstWhere((s) => s is DashboardData);

    verify(() => repo.watchTodaysAppointments()).called(1);
    verify(() => staffRepo.getCurrentStaff()).called(1);
    await bloc.close();
  });

  test('durum güncellemesinden sonra liste yenilenir', () async {
    when(() => staffRepo.getCurrentStaff()).thenAnswer((_) async => staff);
    when(() => repo.updateAppointmentStatus(
          appointmentId: any(named: 'appointmentId'),
          status: any(named: 'status'),
        )).thenAnswer((_) async {});
    final bloc = build()..add(const DashboardLoaded());
    await bloc.stream.firstWhere((s) => s is DashboardData);
    clearInteractions(repo);

    bloc.add(const AppointmentStatusUpdated(
      appointmentId: 'a1',
      status: AppointmentStatus.completed,
    ));
    await untilCalled(() => repo.getTodaysAppointments());

    verify(() => repo.updateAppointmentStatus(
          appointmentId: 'a1',
          status: AppointmentStatus.completed,
        )).called(1);
    await bloc.close();
  });
}
