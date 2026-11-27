import 'package:kuafor_app/core/errors/failures.dart';
import 'package:kuafor_app/features/service/domain/entities/service_draft.dart';
import 'package:kuafor_app/features/service/domain/entities/service_entity.dart';
import 'package:kuafor_app/features/service/domain/repositories/i_service_admin_repository.dart';

ServiceEntity service(
  String id, {
  required int order,
  String? name,
  double price = 100,
  bool isActive = true,
}) =>
    ServiceEntity(
      id: id,
      name: name ?? 'Hizmet $id',
      price: price,
      durationMinutes: 30,
      assignedRole: ServiceRole.master,
      isActive: isActive,
      displayOrder: order,
    );

/// Veriyi bellekte tutar; veritabanı gibi sıraya göre döndürür.
class FakeServiceAdminRepository implements IServiceAdminRepository {
  FakeServiceAdminRepository([List<ServiceEntity> initial = const []])
      : items = [...initial];

  final List<ServiceEntity> items;

  /// Yazma çağrıları, sırayla.
  final List<String> writes = [];
  final List<ServiceDraft> drafts = [];

  Failure? writeFailure;

  /// Bu kadar yazmadan sonrakiler [writeFailure] verir.
  int failAfter = 0;

  Failure? readFailure;

  @override
  Future<List<ServiceEntity>> getAllServices() async {
    if (readFailure != null) throw readFailure!;
    return [...items]
      ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
  }

  @override
  Future<void> createService(
    ServiceDraft draft, {
    required int displayOrder,
  }) async {
    _record('create $displayOrder');
    drafts.add(draft);
    items.add(_apply('new-${items.length}', draft, displayOrder, true));
  }

  @override
  Future<void> updateService(String id, ServiceDraft draft) async {
    _record('update $id');
    drafts.add(draft);
    _replace(
      id,
      (old) => _apply(id, draft, old.displayOrder, old.isActive),
    );
  }

  @override
  Future<void> setActive(String id, {required bool isActive}) async {
    _record('active $id $isActive');
    _replace(id, (old) => _copy(old, isActive: isActive));
  }

  @override
  Future<void> setDisplayOrder(String id, int displayOrder) async {
    _record('order $id $displayOrder');
    _replace(id, (old) => _copy(old, displayOrder: displayOrder));
  }

  void _record(String write) {
    if (writeFailure != null && writes.length >= failAfter) {
      throw writeFailure!;
    }
    writes.add(write);
  }

  void _replace(String id, ServiceEntity Function(ServiceEntity) change) {
    final index = items.indexWhere((s) => s.id == id);
    items[index] = change(items[index]);
  }

  ServiceEntity _apply(
    String id,
    ServiceDraft draft,
    int order,
    bool isActive,
  ) =>
      ServiceEntity(
        id: id,
        name: draft.name,
        description: draft.description,
        price: draft.price,
        durationMinutes: draft.durationMinutes,
        assignedRole: draft.assignedRole,
        apprenticeDurationMinutes: draft.apprenticeDurationMinutes,
        isActive: isActive,
        displayOrder: order,
      );

  ServiceEntity _copy(ServiceEntity s, {bool? isActive, int? displayOrder}) =>
      ServiceEntity(
        id: s.id,
        name: s.name,
        description: s.description,
        price: s.price,
        durationMinutes: s.durationMinutes,
        assignedRole: s.assignedRole,
        apprenticeDurationMinutes: s.apprenticeDurationMinutes,
        isActive: isActive ?? s.isActive,
        displayOrder: displayOrder ?? s.displayOrder,
      );
}
