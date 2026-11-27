import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuafor_app/core/constants/app_strings.dart';
import 'package:kuafor_app/core/errors/failures.dart';
import 'package:kuafor_app/core/theme/app_theme.dart';
import 'package:kuafor_app/features/catalog/domain/entities/catalog_item_draft.dart';
import 'package:kuafor_app/features/catalog/domain/entities/catalog_item_entity.dart';
import 'package:kuafor_app/features/catalog/presentation/bloc/catalog_admin_cubit.dart';
import 'package:kuafor_app/features/catalog/presentation/screens/catalog_admin_screen.dart';
import 'package:kuafor_app/features/catalog/presentation/widgets/catalog_form_dialog.dart';

import 'fake_catalog_admin_repository.dart';

void main() {
  late FakeCatalogAdminRepository repo;

  /// Dar telefon boyutu: taşma (overflow) testi başarısız eder.
  Future<void> pumpScreen(
    WidgetTester tester,
    List<CatalogItemEntity> items,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);

    repo = FakeCatalogAdminRepository(items);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: BlocProvider(
            create: (_) => CatalogAdminCubit(repo)..load(),
            child: const CatalogAdminScreen(),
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
        find.widgetWithText(ElevatedButton, AppStrings.addCatalogItem),
      );

  Future<void> save(WidgetTester tester) =>
      tap(tester, find.widgetWithText(TextButton, AppStrings.save));

  /// Penceredeki kategori düğmesi (ekrandaki süzgeçle aynı yazıyı taşır).
  Finder dialogChip(String label) => find.descendant(
        of: find.byType(CatalogFormDialog),
        matching: find.widgetWithText(ChoiceChip, label),
      );

  testWidgets('seçili kategoriyi gösterir, dar ekrana sığar', (tester) async {
    await pumpScreen(tester, [
      catalogItem(
        'a',
        order: 1,
        title: 'Uzun başlıklı klasik kesim ve sakal tasarımı örneği',
        price: 1280.5,
        isVisible: false,
      ),
      catalogItem('b', order: 1, category: CatalogCategory.fade),
    ]);

    expect(find.text('1280,50 ₺ · ${AppStrings.noImage}'), findsOneWidget);
    expect(find.text(AppStrings.hidden), findsOneWidget);
    expect(find.text('Kayıt b'), findsNothing);

    await tap(tester, find.widgetWithText(ChoiceChip, 'Fade'));

    expect(find.text('Kayıt b'), findsOneWidget);
    expect(
      find.text('${AppStrings.noPrice} · ${AppStrings.noImage}'),
      findsOneWidget,
    );
  });

  testWidgets('boş kategoride bilgi gösterir', (tester) async {
    await pumpScreen(tester, []);
    expect(find.text(AppStrings.noCatalogItems), findsOneWidget);
  });

  testWidgets('eksik veya hatalı form kaydedilmez', (tester) async {
    await pumpScreen(tester, []);
    await openAddForm(tester);
    await enter(tester, 'catalog-price', '1.500');
    await enter(tester, 'catalog-image-url', 'resim.jpg');
    await save(tester);

    expect(find.text('Başlık gerekli'), findsOneWidget);
    expect(find.textContaining('Geçerli bir fiyat'), findsOneWidget);
    expect(find.textContaining('https:// ile başlayan'), findsOneWidget);
    expect(repo.writes, isEmpty);
  });

  testWidgets('yeni kayıt seçilen kategoriye yazılır ve gösterilir',
      (tester) async {
    await pumpScreen(tester, []);
    await openAddForm(tester);
    await tap(tester, dialogChip('Ürünler'));
    await enter(tester, 'catalog-title', '  Saç Kremi ');
    await enter(tester, 'catalog-price', '90,5');
    await save(tester);

    expect(find.byType(CatalogFormDialog), findsNothing);
    expect(
      repo.drafts.single,
      const CatalogItemDraft(
        category: CatalogCategory.product,
        title: 'Saç Kremi',
        price: 90.5,
      ),
    );
    expect(find.text('Saç Kremi'), findsOneWidget);
  });

  testWidgets('düzenleme alanları korur, boşaltılan fiyat silinir',
      (tester) async {
    await pumpScreen(tester, [catalogItem('a', order: 1, price: 150.25)]);
    await tap(tester, find.byTooltip(AppStrings.editCatalogItem));

    expect(find.text('150,25'), findsOneWidget);
    await enter(tester, 'catalog-price', '');
    await save(tester);

    expect(
      repo.drafts.single,
      const CatalogItemDraft(
        category: CatalogCategory.classic,
        title: 'Kayıt a',
      ),
    );
    expect(repo.writes, ['update a null']);
  });

  testWidgets('kayıt hatasında form açık kalır', (tester) async {
    await pumpScreen(tester, []);
    repo.writeFailure = const ServerFailure('reddedildi');
    await openAddForm(tester);
    await enter(tester, 'catalog-title', 'Deneme');
    await save(tester);

    expect(find.byType(CatalogFormDialog), findsOneWidget);
    expect(find.text('Deneme'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(CatalogFormDialog),
        matching: find.text('reddedildi'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('silme onay ister', (tester) async {
    await pumpScreen(tester, [catalogItem('a', order: 1)]);

    await tap(tester, find.byTooltip(AppStrings.delete));
    expect(find.text(AppStrings.deleteCatalogItemNote), findsOneWidget);
    await tap(tester, find.widgetWithText(TextButton, AppStrings.cancel));
    expect(repo.writes, isEmpty);

    await tap(tester, find.byTooltip(AppStrings.delete));
    await tap(tester, find.widgetWithText(TextButton, AppStrings.delete));

    expect(repo.writes, ['delete a']);
    expect(find.text(AppStrings.noCatalogItems), findsOneWidget);
  });
}
