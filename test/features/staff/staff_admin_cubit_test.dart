import 'package:flutter_test/flutter_test.dart';
import 'package:kuafor_app/core/constants/app_strings.dart';
import 'package:kuafor_app/core/errors/failures.dart';
import 'package:kuafor_app/features/staff/domain/entities/break_draft.dart';
import 'package:kuafor_app/features/staff/domain/entities/break_entity.dart';
import 'package:kuafor_app/features/staff/domain/entities/staff_draft.dart';
import 'package:kuafor_app/features/staff/domain/entities/staff_entity.dart';
import 'package:kuafor_app/features/staff/presentation/bloc/staff_admin_cubit.dart';
import 'package:kuafor_app/features/staff/presentation/bloc/staff_detail_cubit.dart';

import 'fake_staff_admin_repositories.dart';

const _draft = StaffDraft(
  name: 'Yeni',
  role: StaffRole.apprentice,
  workingStart: '10:00',
  workingEnd: '18:00',
);

const _breakDraft = BreakDraft(
  dayOfWeek: 1, startTime: '09:00', endTime: '09:30', label: 'Mola',
);

const _lunch = BreakEntity(
  id: 'm1', staffId: 'a', dayOfWeek: 2,
  startTime: '13:00', endTime: '13:30',
);

void main() {
  group('StaffAdminCubit', () {
    late FakeStaffAdminRepository repo;
    late StaffAdminCubit cubit;

    setUp(() async {
      repo = FakeStaffAdminRepository([person('a'), person('b')]);
      cubit = StaffAdminCubit(repo);
      await cubit.load();
    });

    tearDown(() => cubit.close());

    StaffAdminLoaded loaded() => cubit.state as StaffAdminLoaded;

    test('ekleme sonrası listeyi yeniden okur', () async {
      expect(await cubit.create(_draft), isNull);

      expect(loaded().staff.map((s) => s.name).last, 'Yeni');
      expect(loaded().busy, isFalse);
    });

    test('yazma hatası döner ve gösterilir; liste korunur', () async {
      repo.writeFailure = const ServerFailure('son yönetici');

      expect(await cubit.setActive('a', isActive: false), 'son yönetici');

      expect(loaded().message, 'son yönetici');
      expect(loaded().staff.first.isActive, isTrue);
    });

    test('yazma başarılı, yenileme hatalıysa kayıt hatası sayılmaz', () async {
      repo.readFailure = const ServerFailure('bağlantı yok');

      expect(await cubit.create(_draft), isNull);

      expect(loaded().message, AppStrings.adminReloadFailed);
    });

    test('süren işlem varken yenisi başlamaz', () async {
      final first = cubit.create(_draft);

      expect(await cubit.create(_draft), AppStrings.adminBusy);
      await first;
      expect(repo.writes, ['create']);
    });

    test('randevu sayısı alınamazsa null döner', () async {
      repo.upcoming = 3;
      expect(await cubit.upcomingAppointments('a'), 3);

      repo.countFailure = const ServerFailure('x');
      expect(await cubit.upcomingAppointments('a'), isNull);
    });
  });

  group('StaffDetailCubit', () {
    late FakeStaffAdminRepository staffRepo;
    late FakeBreakAdminRepository breakRepo;
    StaffDetailCubit? cubit;

    setUp(() {
      staffRepo = FakeStaffAdminRepository([person('a'), person('b')]);
      breakRepo = FakeBreakAdminRepository([_lunch]);
    });

    tearDown(() => cubit?.close());

    Future<StaffDetailCubit> open(String id) async {
      final opened = cubit = StaffDetailCubit(staffRepo, breakRepo, id);
      await opened.load();
      return opened;
    }

    StaffDetailLoaded loaded() => cubit!.state as StaffDetailLoaded;

    test('personeli, randevu durumunu ve molaları yükler', () async {
      await open('a');

      expect(loaded().staff.id, 'a');
      expect(loaded().takesBookings, isTrue);
      expect(loaded().breaks, [_lunch]);
    });

    test('ikinci usta randevu almıyor görünür', () async {
      await open('b');

      expect(loaded().takesBookings, isFalse);
    });

    test('olmayan personel için mesaj gösterir', () async {
      final opened = await open('yok');

      expect(
        opened.state,
        const StaffDetailError(AppStrings.staffNotFound),
      );
    });

    test('okuma hatasından sonra tekrar denenebilir', () async {
      breakRepo.readFailure = const ServerFailure('bağlantı yok');
      final opened = await open('a');
      expect(opened.state, const StaffDetailError('bağlantı yok'));

      breakRepo.readFailure = null;
      await opened.load();
      expect(loaded().breaks, [_lunch]);
    });

    test('mola ekler, sıralı gösterir ve siler', () async {
      final opened = await open('a');

      expect(await opened.createBreak(_breakDraft), isNull);
      expect(loaded().breaks.map((b) => b.dayOfWeek), [1, 2]);

      expect(await opened.deleteBreak('m1'), isNull);
      expect(loaded().breaks.map((b) => b.dayOfWeek), [1]);
    });

    test('mesai güncellemesi ekrana yansır', () async {
      final opened = await open('a');

      await opened.updateStaff(_draft);

      expect(staffRepo.writes, ['update a']);
      expect(loaded().staff.workingStart, '10:00');
      expect(loaded().takesBookings, isTrue); // tek aktif çırak oldu
    });

    test('yazma hatasında molalar korunur', () async {
      final opened = await open('a');
      breakRepo.writeFailure = const ServerFailure('yetki yok');

      expect(await opened.deleteBreak('m1'), 'yetki yok');

      expect(loaded().message, 'yetki yok');
      expect(loaded().breaks, [_lunch]);
    });
  });
}
