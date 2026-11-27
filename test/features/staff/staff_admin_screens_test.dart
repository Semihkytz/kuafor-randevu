import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuafor_app/core/constants/app_strings.dart';
import 'package:kuafor_app/core/errors/failures.dart';
import 'package:kuafor_app/core/theme/app_theme.dart';
import 'package:kuafor_app/features/admin/domain/repositories/i_admin_access_repository.dart';
import 'package:kuafor_app/features/admin/presentation/bloc/admin_access_cubit.dart';
import 'package:kuafor_app/features/admin/presentation/screens/admin_shell.dart';
import 'package:kuafor_app/features/staff/domain/entities/break_draft.dart';
import 'package:kuafor_app/features/staff/domain/entities/break_entity.dart';
import 'package:kuafor_app/features/staff/domain/entities/staff_draft.dart';
import 'package:kuafor_app/features/staff/domain/entities/staff_entity.dart';
import 'package:kuafor_app/features/staff/presentation/bloc/staff_admin_cubit.dart';
import 'package:kuafor_app/features/staff/presentation/bloc/staff_detail_cubit.dart';
import 'package:kuafor_app/features/staff/presentation/screens/staff_admin_screen.dart';
import 'package:kuafor_app/features/staff/presentation/screens/staff_detail_screen.dart';
import 'package:kuafor_app/features/staff/presentation/widgets/break_form_dialog.dart';
import 'package:kuafor_app/features/staff/presentation/widgets/staff_form_dialog.dart';
import 'package:mocktail/mocktail.dart';

import 'fake_staff_admin_repositories.dart';

class _MockAccessRepo extends Mock implements IAdminAccessRepository {}

void main() {
  late FakeStaffAdminRepository staffRepo;
  late FakeBreakAdminRepository breakRepo;

  /// Dar telefon boyutu: taşma (overflow) testi başarısız eder.
  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.dark, home: Scaffold(body: child)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> enter(WidgetTester tester, String key, String text) async {
    final field = find.byKey(Key(key));
    await tester.ensureVisible(field);
    await tester.enterText(field, text);
    // İmleci görünür yapan kaydırma bitsin; yoksa sonraki kaydırmayı bozar.
    await tester.pumpAndSettle();
  }

  group('Personel listesi', () {
    late List<StaffEntity> opened;

    Future<void> pumpList(
      WidgetTester tester,
      List<StaffEntity> staff,
    ) async {
      opened = [];
      staffRepo = FakeStaffAdminRepository(staff);
      await pump(
        tester,
        BlocProvider(
          create: (_) => StaffAdminCubit(staffRepo)..load(),
          child: StaffAdminScreen(onOpen: opened.add),
        ),
      );
    }

    testWidgets('randevu alanları işaretler ve dar ekrana sığar',
        (tester) async {
      await pumpList(tester, [
        person('a', name: 'Çok uzun adlı usta Abdurrahman Büyükkaraosmanoğlu'),
        person('b'),
      ]);

      expect(find.text(AppStrings.takesBookings), findsOneWidget);
      expect(find.text(AppStrings.takesNoBookings), findsOneWidget);
      expect(find.text('Usta · 09:00–20:00'), findsNWidgets(2));
      expect(find.text(AppStrings.noActiveMaster), findsNothing);
    });

    testWidgets('aktif usta yoksa uyarır', (tester) async {
      await pumpList(tester, [
        person('a', isActive: false),
        person('c', role: StaffRole.apprentice),
      ]);

      expect(find.text(AppStrings.noActiveMaster), findsOneWidget);
    });

    testWidgets('satıra dokunmak ayrıntıyı açar', (tester) async {
      await pumpList(tester, [person('a', name: 'Ali')]);

      await tap(tester, find.text('Ali'));

      expect(opened.single.id, 'a');
    });

    testWidgets('pasife alma randevu sayısını gösterir ve onay ister',
        (tester) async {
      await pumpList(tester, [person('a'), person('b')]);
      staffRepo.upcoming = 4;

      await tap(tester, find.byType(Switch).first);

      expect(find.text(AppStrings.upcomingCount(4)), findsOneWidget);
      expect(find.text(AppStrings.noAutoCancel), findsOneWidget);
      expect(find.text(AppStrings.bookingHandover), findsOneWidget);
      expect(staffRepo.writes, isEmpty);

      await tap(tester, find.text(AppStrings.cancel));
      expect(staffRepo.writes, isEmpty);

      await tap(tester, find.byType(Switch).first);
      await tap(tester, find.text(AppStrings.deactivate));
      expect(staffRepo.writes, ['active a false']);
      expect(find.text(AppStrings.inactive), findsOneWidget);
    });

    testWidgets('sayı alınamazsa bunu söyler', (tester) async {
      await pumpList(tester, [person('a')]);
      staffRepo.countFailure = const ServerFailure('x');

      await tap(tester, find.byType(Switch));

      expect(find.text(AppStrings.upcomingUnknown), findsOneWidget);
    });

    testWidgets('aktifleştirme onay istemez', (tester) async {
      await pumpList(tester, [person('a', isActive: false)]);

      await tap(tester, find.byType(Switch));

      expect(staffRepo.writes, ['active a true']);
    });

    testWidgets('yeni personel formu doğrular ve kaydeder', (tester) async {
      await pumpList(tester, []);
      await tap(
        tester,
        find.widgetWithText(ElevatedButton, AppStrings.addStaff),
      );

      await enter(tester, 'staff-end', '08:00');
      await tap(tester, find.text(AppStrings.save));
      expect(find.text('Ad gerekli'), findsOneWidget);
      expect(find.text('Bitiş başlangıçtan sonra olmalı'), findsOneWidget);
      expect(staffRepo.writes, isEmpty);

      await enter(tester, 'staff-name', '  Veli  ');
      await tap(tester, find.widgetWithText(ChoiceChip, 'Çırak'));
      await enter(tester, 'staff-start', '1000');
      await enter(tester, 'staff-end', '18.30');
      await tap(tester, find.text(AppStrings.save));

      expect(find.byType(StaffFormDialog), findsNothing);
      expect(
        staffRepo.drafts.single,
        const StaffDraft(
          name: 'Veli',
          role: StaffRole.apprentice,
          workingStart: '10:00',
          workingEnd: '18:30',
        ),
      );
    });
  });

  group('Personel ayrıntısı', () {
    final today = DateTime(2030, 1, 9); // Çarşamba

    Future<void> pumpDetail(
      WidgetTester tester, [
      List<BreakEntity> breaks = const [],
    ]) async {
      staffRepo = FakeStaffAdminRepository([person('a', name: 'Ali')]);
      breakRepo = FakeBreakAdminRepository(breaks);
      await pump(
        tester,
        BlocProvider(
          create: (_) => StaffDetailCubit(staffRepo, breakRepo, 'a')..load(),
          child: StaffDetailScreen(now: () => today),
        ),
      );
    }

    Future<void> openAddBreak(WidgetTester tester) => tap(
          tester,
          find.widgetWithText(ElevatedButton, AppStrings.addBreak),
        );

    testWidgets('haftalık ve geçmiş molayı gösterir', (tester) async {
      await pumpDetail(tester, [
        BreakEntity(
          id: 'm2', staffId: 'a', date: DateTime(2030, 1, 8),
          startTime: '09:00', endTime: '20:00', label: 'İzin',
        ),
        const BreakEntity(
          id: 'm1', staffId: 'a', dayOfWeek: 1,
          startTime: '13:00', endTime: '13:30', label: 'Öğle Molası',
        ),
      ]);

      expect(find.text('Mesai: 09:00–20:00'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('08.01.2030 (geçmiş)'), 100);
      expect(find.text('09:00–20:00 · İzin'), findsOneWidget);
    });

    testWidgets('haftalık mola bugünün günüyle açılır ve kaydedilir',
        (tester) async {
      await pumpDetail(tester);
      await openAddBreak(tester);

      await tap(tester, find.text(AppStrings.save));
      expect(find.text('Saati SS:DD biçiminde girin'), findsNWidgets(2));

      await enter(tester, 'break-start', '13:00');
      await enter(tester, 'break-end', '13:30');
      await tap(tester, find.text(AppStrings.save));

      expect(find.byType(BreakFormDialog), findsNothing);
      expect(
        breakRepo.drafts.single,
        const BreakDraft(
          dayOfWeek: 3, startTime: '13:00', endTime: '13:30', label: 'Mola',
        ),
      );
    });

    testWidgets('tek seferlik molada geçmiş tarih reddedilir', (tester) async {
      await pumpDetail(tester);
      await openAddBreak(tester);

      await tap(tester, find.widgetWithText(ChoiceChip, AppStrings.oneTime));
      await enter(tester, 'break-date', '09.01.2029');
      await enter(tester, 'break-start', '09:00');
      await enter(tester, 'break-end', '20:00');
      await tap(tester, find.text(AppStrings.save));

      expect(find.text('Geçmiş bir tarih girilemez'), findsOneWidget);
      expect(breakRepo.writes, isEmpty);

      await enter(tester, 'break-date', '10.01.2030');
      await tap(tester, find.text(AppStrings.save));

      expect(breakRepo.drafts.single.date, DateTime(2030, 1, 10));
      expect(breakRepo.drafts.single.dayOfWeek, isNull);
    });

    testWidgets('silme onay ister', (tester) async {
      await pumpDetail(tester, const [
        BreakEntity(
          id: 'm1', staffId: 'a', dayOfWeek: 1,
          startTime: '13:00', endTime: '13:30',
        ),
      ]);

      await tap(tester, find.byTooltip(AppStrings.delete));
      await tap(tester, find.text(AppStrings.cancel));
      expect(breakRepo.writes, isEmpty);

      await tap(tester, find.byTooltip(AppStrings.delete));
      await tap(tester, find.widgetWithText(TextButton, AppStrings.delete));

      expect(breakRepo.writes, ['delete m1']);
      expect(find.text(AppStrings.noBreaks), findsOneWidget);
    });

    testWidgets('düzenleme penceresi kayıtlı mesaiyle açılır', (tester) async {
      await pumpDetail(tester);

      await tap(tester, find.byTooltip(AppStrings.editStaff));
      await tap(tester, find.text(AppStrings.save));

      expect(staffRepo.drafts.single.workingStart, '09:00');
      expect(staffRepo.drafts.single.workingEnd, '20:00');
    });
  });

  group('AdminShell alt sayfa', () {
    testWidgets('menüde bulunulan bölüme dokunmak listeye döner',
        (tester) async {
      final access = _MockAccessRepo();
      when(() => access.isAdmin()).thenAnswer((_) async => true);
      final selected = <AdminSection>[];

      await pump(
        tester,
        BlocProvider(
          create: (_) => AdminAccessCubit(access)..check(),
          child: AdminShell(
            section: AdminSection.staff,
            subPage: true,
            exitTooltip: AppStrings.backToStaff,
            onSelect: selected.add,
            onExit: () {},
            builder: (_) => const SizedBox(),
          ),
        ),
      );

      expect(find.byTooltip(AppStrings.backToStaff), findsOneWidget);
      await tap(
        tester,
        find.widgetWithText(NavigationDestination, AppStrings.staffSection),
      );
      expect(selected, [AdminSection.staff]);
    });
  });
}
