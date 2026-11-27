import 'package:kuafor_app/core/errors/failures.dart';
import 'package:kuafor_app/features/staff/domain/entities/break_draft.dart';
import 'package:kuafor_app/features/staff/domain/entities/break_entity.dart';
import 'package:kuafor_app/features/staff/domain/entities/staff_draft.dart';
import 'package:kuafor_app/features/staff/domain/entities/staff_entity.dart';
import 'package:kuafor_app/features/staff/domain/repositories/i_break_admin_repository.dart';
import 'package:kuafor_app/features/staff/domain/repositories/i_staff_admin_repository.dart';

StaffEntity person(
  String id, {
  String? name,
  StaffRole role = StaffRole.master,
  bool isActive = true,
}) =>
    StaffEntity(
      id: id,
      name: name ?? 'Kişi $id',
      role: role,
      isActive: isActive,
      workingStart: '09:00:00',
      workingEnd: '20:00:00',
    );

/// Veriyi bellekte, kayıt sırasıyla tutar.
class FakeStaffAdminRepository implements IStaffAdminRepository {
  FakeStaffAdminRepository([List<StaffEntity> initial = const []])
      : items = [...initial];

  final List<StaffEntity> items;

  /// Yazma çağrıları, sırayla.
  final List<String> writes = [];
  final List<StaffDraft> drafts = [];

  Failure? writeFailure;
  Failure? readFailure;

  int upcoming = 0;
  Failure? countFailure;

  @override
  Future<List<StaffEntity>> getAllStaff() async {
    if (readFailure != null) throw readFailure!;
    return [...items];
  }

  @override
  Future<void> createStaff(StaffDraft draft) async {
    _record('create');
    drafts.add(draft);
    items.add(_apply('new-${items.length}', draft, true));
  }

  @override
  Future<void> updateStaff(String id, StaffDraft draft) async {
    _record('update $id');
    drafts.add(draft);
    final index = items.indexWhere((s) => s.id == id);
    items[index] = _apply(id, draft, items[index].isActive);
  }

  @override
  Future<void> setActive(String id, {required bool isActive}) async {
    _record('active $id $isActive');
    final index = items.indexWhere((s) => s.id == id);
    final old = items[index];
    items[index] = StaffEntity(
      id: old.id,
      name: old.name,
      role: old.role,
      phone: old.phone,
      workingStart: old.workingStart,
      workingEnd: old.workingEnd,
      isActive: isActive,
    );
  }

  @override
  Future<int> countUpcomingAppointments(String staffId) async {
    if (countFailure != null) throw countFailure!;
    return upcoming;
  }

  void _record(String write) {
    if (writeFailure != null) throw writeFailure!;
    writes.add(write);
  }

  StaffEntity _apply(String id, StaffDraft draft, bool isActive) => StaffEntity(
        id: id,
        name: draft.name,
        role: draft.role,
        phone: draft.phone,
        workingStart: draft.workingStart,
        workingEnd: draft.workingEnd,
        isActive: isActive,
      );
}

class FakeBreakAdminRepository implements IBreakAdminRepository {
  FakeBreakAdminRepository([List<BreakEntity> initial = const []])
      : items = [...initial];

  final List<BreakEntity> items;
  final List<String> writes = [];
  final List<BreakDraft> drafts = [];

  Failure? writeFailure;
  Failure? readFailure;

  @override
  Future<List<BreakEntity>> getBreaks(String staffId) async {
    if (readFailure != null) throw readFailure!;
    return items.where((b) => b.staffId == staffId).toList();
  }

  @override
  Future<void> createBreak(String staffId, BreakDraft draft) async {
    _record('create $staffId');
    drafts.add(draft);
    items.add(_apply('new-${items.length}', staffId, draft));
  }

  @override
  Future<void> updateBreak(String id, BreakDraft draft) async {
    _record('update $id');
    drafts.add(draft);
    final index = items.indexWhere((b) => b.id == id);
    items[index] = _apply(id, items[index].staffId, draft);
  }

  @override
  Future<void> deleteBreak(String id) async {
    _record('delete $id');
    items.removeWhere((b) => b.id == id);
  }

  void _record(String write) {
    if (writeFailure != null) throw writeFailure!;
    writes.add(write);
  }

  BreakEntity _apply(String id, String staffId, BreakDraft draft) =>
      BreakEntity(
        id: id,
        staffId: staffId,
        dayOfWeek: draft.dayOfWeek,
        date: draft.date,
        startTime: draft.startTime,
        endTime: draft.endTime,
        label: draft.label,
      );
}
