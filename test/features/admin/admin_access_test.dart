import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuafor_app/core/constants/app_strings.dart';
import 'package:kuafor_app/features/admin/domain/repositories/i_admin_access_repository.dart';
import 'package:kuafor_app/features/admin/presentation/bloc/admin_access_cubit.dart';
import 'package:kuafor_app/features/admin/presentation/screens/admin_shell.dart';
import 'package:kuafor_app/features/admin/presentation/widgets/admin_panel_button.dart';
import 'package:mocktail/mocktail.dart';

class _MockAccessRepo extends Mock implements IAdminAccessRepository {}

/// Kaç kez kurulduğunu sayar.
class _Probe extends StatefulWidget {
  const _Probe(this.onInit);
  final VoidCallback onInit;

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) => const Text('bölüm içeriği');
}

void main() {
  late _MockAccessRepo repo;

  setUp(() => repo = _MockAccessRepo());

  void answer(bool isAdmin) =>
      when(() => repo.isAdmin()).thenAnswer((_) async => isAdmin);

  group('AdminAccessCubit', () {
    Future<void> expectStates(AdminAccessState result) async {
      final cubit = AdminAccessCubit(repo);
      final states = expectLater(
        cubit.stream,
        emitsInOrder([const AdminAccessChecking(), result]),
      );
      await cubit.check();
      await states;
      await cubit.close();
    }

    test('yöneticiye izin verir', () async {
      answer(true);
      await expectStates(const AdminAccessGranted());
    });

    test('yönetici olmayanı reddeder', () async {
      answer(false);
      await expectStates(const AdminAccessDenied());
    });

    test('sorgu hata verirse izin vermez', () async {
      when(() => repo.isAdmin()).thenThrow(Exception('RPC yok'));
      await expectStates(const AdminAccessError());
    });

    test('cevap gelmeden kapanırsa hata vermez', () async {
      answer(true);
      final cubit = AdminAccessCubit(repo);
      final pending = cubit.check();
      await cubit.close();
      await expectLater(pending, completes);
    });
  });

  group('AdminShell', () {
    late int builds;
    late List<AdminSection> selected;

    setUp(() {
      builds = 0;
      selected = [];
    });

    Future<void> pumpShell(WidgetTester tester, {required Size size}) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider(
            create: (_) => AdminAccessCubit(repo)..check(),
            child: AdminShell(
              section: AdminSection.home,
              onSelect: selected.add,
              onExit: () {},
              builder: (_) => _Probe(() => builds++),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    const phone = Size(360, 740);
    const desktop = Size(1200, 800);

    testWidgets('yetkisiz kullanıcıda bölüm hiç kurulmaz', (tester) async {
      answer(false);
      await pumpShell(tester, size: phone);

      expect(find.text(AppStrings.adminDenied), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(builds, 0);
    });

    testWidgets('sorgu hatasında tekrar denenebilir', (tester) async {
      when(() => repo.isAdmin()).thenThrow(Exception('bağlantı yok'));
      await pumpShell(tester, size: phone);
      expect(builds, 0);

      answer(true);
      await tester.tap(find.text(AppStrings.retry));
      await tester.pumpAndSettle();

      expect(find.text('bölüm içeriği'), findsOneWidget);
    });

    testWidgets('telefonda alt menü gösterir', (tester) async {
      answer(true);
      await pumpShell(tester, size: phone);

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);

      await tester.tap(find.text(AppStrings.services));
      expect(selected, [AdminSection.services]);
    });

    testWidgets('geniş ekranda yan menü gösterir', (tester) async {
      answer(true);
      await pumpShell(tester, size: desktop);

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);

      await tester.tap(find.text(AppStrings.services));
      expect(selected, [AdminSection.services]);
    });

    testWidgets('genişlik değişince bölüm yeniden kurulmaz', (tester) async {
      answer(true);
      await pumpShell(tester, size: desktop);

      tester.view.physicalSize = phone;
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsOneWidget);

      tester.view.physicalSize = desktop;
      await tester.pumpAndSettle();

      expect(builds, 1);
    });
  });

  group('AdminPanelButton', () {
    Future<void> pumpButton(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BlocProvider(
              create: (_) => AdminAccessCubit(repo)..check(),
              child: AdminPanelButton(onPressed: () {}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('yöneticiye görünür', (tester) async {
      answer(true);
      await pumpButton(tester);
      expect(find.byType(IconButton), findsOneWidget);
    });

    testWidgets('yönetici olmayana görünmez', (tester) async {
      answer(false);
      await pumpButton(tester);
      expect(find.byType(IconButton), findsNothing);
    });
  });
}
