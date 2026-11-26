import 'package:supabase_flutter/supabase_flutter.dart';
import '../../domain/entities/staff_entity.dart';
import '../../domain/repositories/i_staff_repository.dart';
import '../models/staff_model.dart';

class StaffRepositoryImpl implements IStaffRepository {
  StaffRepositoryImpl(this._client);
  final SupabaseClient _client;

  // user_id bilinçli olarak dışarıda: anonim istemciye Auth kimliği verilmez.
  static const _columns =
      'id, name, role, phone, avatar_url, working_start, working_end, is_active';

  @override
  Future<List<StaffEntity>> getActiveStaff() async {
    final response = await _client
        .from('staff')
        .select(_columns)
        .eq('is_active', true)
        .order('created_at');

    return (response as List)
        .map((e) => StaffModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<StaffEntity?> getCurrentStaff() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return null;

    final row = await _client
        .from('staff')
        .select(_columns)
        .eq('user_id', userId)
        .eq('is_active', true)
        .maybeSingle();

    return row == null ? null : StaffModel.fromJson(row);
  }
}
