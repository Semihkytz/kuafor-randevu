import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuafor_app/core/constants/app_strings.dart';
import 'package:kuafor_app/core/theme/app_theme.dart';
import 'package:kuafor_app/features/catalog/domain/entities/catalog_item_entity.dart';
import 'package:kuafor_app/features/catalog/domain/repositories/i_catalog_repository.dart';
import 'package:kuafor_app/features/catalog/domain/usecases/get_catalog_items.dart';
import 'package:kuafor_app/features/catalog/presentation/bloc/catalog_cubit.dart';
import 'package:kuafor_app/features/catalog/presentation/screens/catalog_screen.dart';
import 'package:kuafor_app/features/salon/domain/entities/salon_entity.dart';
import 'package:kuafor_app/features/service/domain/usecases/get_services.dart';
import 'package:kuafor_app/features/service/presentation/bloc/service_list_cubit.dart';

import '../appointment/booking_fakes.dart';

class _Catalog implements ICatalogRepository {
  @override
  Future<List<CatalogItemEntity>> getCatalogItems(String salonId) async =>
      const [
        CatalogItemEntity(
          id: 'm', category: CatalogCategory.fade, title: 'Low Fade',
          isVisible: true, displayOrder: 1,
        ),
      ];
}

void main() {
  const salon = SalonEntity(
    id: 'salon-1', slug: 'usta', name: 'Usta Berber',
    district: 'Kadıköy', city: 'İstanbul',
  );

  Future<List<String?>> pumpCatalog(
    WidgetTester tester, {
    String? koltuk,
  }) async {
    tester.view.physicalSize = const Size(360, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final booked = <String?>[];
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (_) =>
                CatalogCubit(GetCatalogItems(_Catalog()), salon.id)..loadAll(),
          ),
          BlocProvider(
            create: (_) =>
                ServiceListCubit(GetServices(FakeServices()), salon.id)
                  ..load(),
          ),
        ],
        child: CatalogView(
          salon: salon,
          koltukId: koltuk,
          onBook: booked.add,
          onBack: () {},
          onStaffLogin: () {},
        ),
      ),
    ));
    await tester.pumpAndSettle();
    return booked;
  }

  testWidgets('salon adı ve koltuk numarası gösterilir', (tester) async {
    await pumpCatalog(tester, koltuk: '2');

    expect(find.text('Usta Berber'), findsOneWidget);
    expect(find.text('Kadıköy, İstanbul · Koltuk #2'), findsOneWidget);
  });

  testWidgets('model seçilmeden istek randevuya geçmez', (tester) async {
    final booked = await pumpCatalog(tester);

    await tester.tap(find.text(AppStrings.wantThisStyle));
    await tester.pump();

    expect(booked, isEmpty);
    expect(find.text(AppStrings.pickStyleFirst), findsOneWidget);
  });

  testWidgets('seçilen model randevuya taşınır', (tester) async {
    final booked = await pumpCatalog(tester);

    await tester.tap(find.text('Low Fade'));
    await tester.pumpAndSettle();
    expect(find.text('İstenen model: Low Fade'), findsOneWidget);

    await tester.tap(find.text(AppStrings.wantThisStyle));
    await tester.tap(find.text(AppStrings.bookNow));

    expect(booked, ['Low Fade', null]);
  });
}
