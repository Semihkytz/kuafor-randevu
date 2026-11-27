import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/supabase/admin_requests.dart';
import '../../domain/entities/break_draft.dart';
import '../../domain/entities/break_entity.dart';
import '../../domain/repositories/i_break_admin_repository.dart';
import '../models/break_model.dart';

class BreakAdminRepositoryImpl implements IBreakAdminRepository {
  BreakAdminRepositoryImpl(this._client);
  final SupabaseClient _client;

  @override
  Future<List<BreakEntity>> getBreaks(String staffId) async {
    final response = await adminRead(
      () => _client.from('breaks').select().eq('staff_id', staffId),
    );
    return response.map(BreakModel.fromJson).toList();
  }

  @override
  Future<void> createBreak(String staffId, BreakDraft draft) {
    return adminWrite(
      () => _client.from('breaks').insert({
        'staff_id': staffId,
        ...BreakModel.draftToJson(draft),
      }).select('id'),
    );
  }

  @override
  Future<void> updateBreak(String id, BreakDraft draft) {
    return adminWrite(
      () => _client
          .from('breaks')
          .update(BreakModel.draftToJson(draft))
          .eq('id', id)
          .select('id'),
    );
  }

  @override
  Future<void> deleteBreak(String id) {
    return adminWrite(
      () => _client.from('breaks').delete().eq('id', id).select('id'),
    );
  }
}
