import 'package:flutter_test/flutter_test.dart';
import 'package:kuafor_app/core/constants/app_strings.dart';
import 'package:kuafor_app/core/errors/failures.dart';
import 'package:kuafor_app/features/catalog/domain/entities/catalog_item_draft.dart';
import 'package:kuafor_app/features/catalog/domain/entities/catalog_item_entity.dart';
import 'package:kuafor_app/features/catalog/presentation/bloc/catalog_admin_cubit.dart';

import 'fake_catalog_admin_repository.dart';

void main() {
  late FakeCatalogAdminRepository repo;
  late CatalogAdminCubit cubit;

  /// İki kategori; sıra numaraları kategori içinde (seed.sql gibi).
  Future<void> load() async {
    repo = FakeCatalogAdminRepository([
      catalogItem('k1', order: 1),
      catalogItem('f1', order: 1, category: CatalogCategory.fade),
      catalogItem('k2', order: 2),
      catalogItem('f2', order: 2, category: CatalogCategory.fade),
      catalogItem('f3', order: 3, category: CatalogCategory.fade),
    ]);
    cubit = CatalogAdminCubit(repo);
    await cubit.load();
  }

  setUp(load);
  tearDown(() => cubit.close());

  CatalogAdminLoaded loaded() => cubit.state as CatalogAdminLoaded;

  List<String> ids(CatalogCategory category) =>
      loaded().inCategory(category).map((i) => i.id).toList();

  const fadeDraft = CatalogItemDraft(
    category: CatalogCategory.fade,
    title: 'Yeni',
  );

  test('kategoriye göre ayırır', () {
    expect(ids(CatalogCategory.classic), ['k1', 'k2']);
    expect(ids(CatalogCategory.fade), ['f1', 'f2', 'f3']);
    expect(ids(CatalogCategory.beard), isEmpty);
  });

  test('yükleme hatasını gösterir, tekrar denenebilir', () async {
    repo.readFailure = const ServerFailure('bağlantı yok');
    await cubit.load();
    expect(cubit.state, const CatalogAdminError('bağlantı yok'));

    repo.readFailure = null;
    await cubit.load();
    expect(loaded().items, hasLength(5));
  });

  test('yeni kayıt kendi kategorisinin sonuna eklenir', () async {
    await cubit.create(fadeDraft);
    await cubit.create(
      const CatalogItemDraft(category: CatalogCategory.beard, title: 'İlk'),
    );

    expect(repo.writes, ['create 4', 'create 1']);
  });

  test('aynı kategoride düzenleme sırayı yazmaz', () async {
    final item = loaded().items.firstWhere((i) => i.id == 'f2');

    await cubit.update(item, fadeDraft);

    expect(repo.writes, ['update f2 null']);
  });

  test('kategorisi değişen kayıt yeni kategorinin sonuna gider', () async {
    final item = loaded().items.firstWhere((i) => i.id == 'k1');

    await cubit.update(item, fadeDraft);

    expect(repo.writes, ['update k1 4']);
    expect(ids(CatalogCategory.fade), ['f1', 'f2', 'f3', 'k1']);
  });

  test('gizleme listeyi günceller', () async {
    await cubit.setVisible('k1', isVisible: false);

    expect(repo.writes, ['visible k1 false']);
    expect(loaded().items.firstWhere((i) => i.id == 'k1').isVisible, isFalse);
  });

  test('taşıma yalnızca kendi kategorisinde yapılır', () async {
    await cubit.move('f3', -1);

    expect(repo.writes, ['order f3 2', 'order f2 3']);
    expect(ids(CatalogCategory.fade), ['f1', 'f3', 'f2']);
    expect(ids(CatalogCategory.classic), ['k1', 'k2']);
  });

  test('kategori dışına taşıma bir şey yazmaz', () async {
    await cubit.move('k1', -1);
    await cubit.move('k2', 1);
    await cubit.move('yok', 1);

    expect(repo.writes, isEmpty);
  });

  test('silme kaydı listeden çıkarır', () async {
    expect(await cubit.delete('f1'), isNull);

    expect(ids(CatalogCategory.fade), ['f2', 'f3']);
    expect(loaded().message, isNull);
  });

  test('dosya temizlenemezse silme başarılı sayılır, uyarı gösterilir',
      () async {
    repo.imageCleaned = false;

    expect(await cubit.delete('f1'), isNull);

    expect(ids(CatalogCategory.fade), ['f2', 'f3']);
    expect(loaded().message, AppStrings.imageCleanupFailed);
  });

  test('yazma hatasında mesaj döner ve liste korunur', () async {
    repo.writeFailure = const ServerFailure('reddedildi');

    expect(await cubit.delete('f1'), 'reddedildi');

    expect(loaded().items, hasLength(5));
    expect(loaded().message, 'reddedildi');
    expect(loaded().busy, isFalse);
  });

  test('işlem sürerken ikinci yazma başlatılmaz', () async {
    final first = cubit.setVisible('k1', isVisible: false);

    expect(await cubit.delete('k2'), AppStrings.adminBusy);
    await first;

    expect(repo.writes, ['visible k1 false']);
  });
}
