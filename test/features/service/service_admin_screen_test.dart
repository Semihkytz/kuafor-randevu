import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuafor_app/core/constants/app_strings.dart';
import 'package:kuafor_app/core/errors/failures.dart';
import 'package:kuafor_app/core/theme/app_theme.dart';
import 'package:kuafor_app/features/service/domain/entities/service_draft.dart';
import 'package:kuafor_app/features/service/domain/entities/service_entity.dart';
import 'package:kuafor_app/features/service/presentation/bloc/service_admin_cubit.dart';
import 'package:kuafor_app/features/service/presentation/screens/service_admin_screen.dart';
import 'package:kuafor_app/features/service/presentation/widgets/service_form_dialog.dart';

import 'fake_service_admin_repository.dart';

void main() {
  late FakeServiceAdminRepository repo;

  /// Dar telefon boyutu: taşma (overflow) testi başarısız eder.
  Future<void> pumpScreen(
    WidgetTester tester,
    List<ServiceEntity> services,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);

    repo = FakeServiceAdminRepository(services);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: BlocProvider(
            create: (_) => ServiceAdminCubit(repo)..load(),
            child: const ServiceAdminScreen(),
          ),
        ),
      ),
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

  Future<void> openAddForm(WidgetTester tester) => tap(
        tester,
        find.widgetWithText(ElevatedButton, AppStrings.addService),
      );

  testWidgets('uzun adlı ve pasif hizmetler dar ekrana sığar', (tester) async {
    await pumpScreen(tester, [
      const ServiceEntity(
        id: 'a',
        name: 'Komple bakım: yıkama, kesim, sakal tasarımı ve cilt maskesi',
        price: 1280.5,
        durationMinutes: 125,
        assignedRole: ServiceRole.both,
        apprenticeDurationMinutes: 35,
        displayOrder: 1,
      ),
      service('b', order: 2, isActive: false),
    ]);

    expect(
      find.text('1280,50 ₺ · 125 dk (çırak 35 + usta 90) · Usta + Çırak'),
      findsOneWidget,
    );
    expect(find.text(AppStrings.inactive), findsOneWidget);
  });

  testWidgets('boş listede bilgi gösterir', (tester) async {
    await pumpScreen(tester, []);
    expect(find.text(AppStrings.noServices), findsOneWidget);
  });

  testWidgets('eksik form kaydedilmez', (tester) async {
    await pumpScreen(tester, []);
    await openAddForm(tester);

    await tap(tester, find.text(AppStrings.save));

    expect(find.text('Hizmet adı gerekli'), findsOneWidget);
    expect(repo.writes, isEmpty);
  });

  testWidgets('birleşik hizmet çırak süresi ister ve kaydeder', (tester) async {
    await pumpScreen(tester, []);
    await openAddForm(tester);

    await enter(tester, 'service-name', '  Yıkama + Kesim  ');
    await enter(tester, 'service-price', '180,50');
    await tap(tester, find.widgetWithText(ChoiceChip, 'Usta + Çırak'));
    await enter(tester, 'service-duration', '45');
    await enter(tester, 'service-apprentice-duration', '45');
    await tap(tester, find.text(AppStrings.save));

    expect(find.text('Çırak süresi toplam süreden kısa olmalı'), findsOneWidget);
    expect(repo.writes, isEmpty);

    await enter(tester, 'service-apprentice-duration', '15');
    await tap(tester, find.text(AppStrings.save));

    expect(find.byType(ServiceFormDialog), findsNothing);
    expect(
      repo.drafts.single,
      const ServiceDraft(
        name: 'Yıkama + Kesim',
        price: 180.5,
        durationMinutes: 45,
        assignedRole: ServiceRole.both,
        apprenticeDurationMinutes: 15,
      ),
    );
  });

  testWidgets('rol tekliye dönünce çırak süresi gönderilmez', (tester) async {
    await pumpScreen(tester, [
      const ServiceEntity(
        id: 'a',
        name: 'Bakım',
        price: 150.75,
        durationMinutes: 45,
        assignedRole: ServiceRole.both,
        apprenticeDurationMinutes: 15,
        displayOrder: 1,
      ),
    ]);
    await tap(tester, find.byTooltip(AppStrings.editService));

    await tap(tester, find.widgetWithText(ChoiceChip, 'Usta'));
    expect(find.byKey(const Key('service-apprentice-duration')), findsNothing);
    await tap(tester, find.text(AppStrings.save));

    expect(repo.writes, ['update a']);
    expect(repo.drafts.single.apprenticeDurationMinutes, isNull);
    // Kuruşlu fiyat düzenleme formundan yuvarlanmadan geçer.
    expect(repo.drafts.single.price, 150.75);
  });

  testWidgets('kayıt hatasında form açık kalır, girilenler durur',
      (tester) async {
    await pumpScreen(tester, [service('a', order: 1, name: 'Kesim')]);
    await tap(tester, find.byTooltip(AppStrings.editService));
    repo.writeFailure = const ServerFailure('yetki yok');

    await enter(tester, 'service-name', 'Yeni ad');
    await tap(tester, find.text(AppStrings.save));

    expect(find.byType(ServiceFormDialog), findsOneWidget);
    expect(find.text('Yeni ad'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(ServiceFormDialog),
        matching: find.text('yetki yok'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('anahtar hizmeti pasife alır', (tester) async {
    await pumpScreen(tester, [service('a', order: 1)]);

    await tap(tester, find.byType(Switch));

    expect(repo.writes, ['active a false']);
    expect(find.text(AppStrings.inactive), findsOneWidget);
  });

  testWidgets('ok düğmeleri sıralar; uçlarda kapalıdır', (tester) async {
    await pumpScreen(tester, [
      service('a', order: 1),
      service('b', order: 2),
    ]);

    bool enabled(IconData icon, int index) =>
        tester
            .widget<IconButton>(find.widgetWithIcon(IconButton, icon).at(index))
            .onPressed !=
        null;

    expect(enabled(Icons.arrow_upward, 0), isFalse);
    expect(enabled(Icons.arrow_downward, 1), isFalse);

    await tap(tester, find.byTooltip(AppStrings.moveDown).first);

    expect(repo.writes, ['order b 1', 'order a 2']);
  });
}
