import 'package:kuafor_app/core/errors/failures.dart';
import 'package:kuafor_app/features/catalog/domain/entities/catalog_item_draft.dart';
import 'package:kuafor_app/features/catalog/domain/entities/catalog_item_entity.dart';
import 'package:kuafor_app/features/catalog/domain/repositories/i_catalog_admin_repository.dart';

CatalogItemEntity catalogItem(
  String id, {
  required int order,
  CatalogCategory category = CatalogCategory.classic,
  String? title,
  double? price,
  String? imageUrl,
  bool isVisible = true,
}) =>
    CatalogItemEntity(
      id: id,
      category: category,
      title: title ?? 'Kayıt $id',
      price: price,
      imageUrl: imageUrl,
      isVisible: isVisible,
      displayOrder: order,
    );

/// Veriyi bellekte tutar; veritabanı gibi sıraya göre döndürür.
class FakeCatalogAdminRepository implements ICatalogAdminRepository {
  FakeCatalogAdminRepository([List<CatalogItemEntity> initial = const []])
      : items = [...initial];

  final List<CatalogItemEntity> items;

  /// Yazma çağrıları, sırayla.
  final List<String> writes = [];
  final List<CatalogItemDraft> drafts = [];

  Failure? writeFailure;
  Failure? readFailure;

  /// `false`: silme sonrası görsel dosyası temizlenemedi.
  bool imageCleaned = true;

  @override
  Future<List<CatalogItemEntity>> getAllItems() async {
    if (readFailure != null) throw readFailure!;
    return [...items]
      ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
  }

  @override
  Future<void> createItem(
    CatalogItemDraft draft, {
    required int displayOrder,
  }) async {
    _record('create $displayOrder');
    drafts.add(draft);
    items.add(_apply('new-${items.length}', draft, displayOrder, true));
  }

  @override
  Future<void> updateItem(
    String id,
    CatalogItemDraft draft, {
    int? displayOrder,
  }) async {
    _record('update $id $displayOrder');
    drafts.add(draft);
    _replace(
      id,
      (old) => _apply(
        id,
        draft,
        displayOrder ?? old.displayOrder,
        old.isVisible,
      ),
    );
  }

  @override
  Future<void> setVisible(String id, {required bool isVisible}) async {
    _record('visible $id $isVisible');
    _replace(id, (old) => _copy(old, isVisible: isVisible));
  }

  @override
  Future<void> setDisplayOrder(String id, int displayOrder) async {
    _record('order $id $displayOrder');
    _replace(id, (old) => _copy(old, displayOrder: displayOrder));
  }

  @override
  Future<bool> deleteItem(String id) async {
    _record('delete $id');
    items.removeWhere((i) => i.id == id);
    return imageCleaned;
  }

  void _record(String write) {
    if (writeFailure != null) throw writeFailure!;
    writes.add(write);
  }

  void _replace(
    String id,
    CatalogItemEntity Function(CatalogItemEntity) change,
  ) {
    final index = items.indexWhere((i) => i.id == id);
    items[index] = change(items[index]);
  }

  CatalogItemEntity _apply(
    String id,
    CatalogItemDraft draft,
    int order,
    bool isVisible,
  ) =>
      CatalogItemEntity(
        id: id,
        category: draft.category,
        title: draft.title,
        description: draft.description,
        imageUrl: draft.imageUrl,
        price: draft.price,
        isVisible: isVisible,
        displayOrder: order,
      );

  CatalogItemEntity _copy(
    CatalogItemEntity i, {
    bool? isVisible,
    int? displayOrder,
  }) =>
      CatalogItemEntity(
        id: i.id,
        category: i.category,
        title: i.title,
        description: i.description,
        imageUrl: i.imageUrl,
        price: i.price,
        isVisible: isVisible ?? i.isVisible,
        displayOrder: displayOrder ?? i.displayOrder,
      );
}
