import '../entities/break_draft.dart';
import '../entities/break_entity.dart';

/// Yönetim paneli mola işlemleri (yazma: `is_admin()`, 005). Hata durumunda
/// [Failure] fırlatılır. Molalar kalıcı silinir.
abstract interface class IBreakAdminRepository {
  Future<List<BreakEntity>> getBreaks(String staffId);

  Future<void> createBreak(String staffId, BreakDraft draft);

  Future<void> updateBreak(String id, BreakDraft draft);

  Future<void> deleteBreak(String id);
}
