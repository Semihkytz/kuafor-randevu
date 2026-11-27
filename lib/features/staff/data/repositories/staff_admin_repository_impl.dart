import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/supabase/admin_requests.dart';
import '../../domain/entities/staff_draft.dart';
import '../../domain/entities/staff_entity.dart';
import '../../domain/repositories/i_staff_admin_repository.dart';
import '../models/staff_model.dart';

class StaffAdminRepositoryImpl implements IStaffAdminRepository {
  StaffAdminRepositoryImpl(this._client);
  final SupabaseClient _client;

  /// `user_id` ve `is_admin` panelde kullanılmaz.
  static const _columns =
      'id, name, role, phone, avatar_url, working_start, working_end, is_active';

  @override
  Future<List<StaffEntity>> getAllStaff() async {
    final response = await adminRead(
      () => _client
          .from('staff')
          .select(_columns)
          // Randevu akışıyla aynı sıra (bkz. StaffRepositoryImpl).
          .order('created_at', ascending: true)
          .order('id', ascending: true),
    );
    return response.map(StaffModel.fromJson).toList();
  }

  @override
  Future<void> createStaff(StaffDraft draft) {
    return adminWrite(
      () => _client
          .from('staff')
          .insert(StaffModel.draftToJson(draft))
          .select('id'),
    );
  }

  @override
  Future<void> updateStaff(String id, StaffDraft draft) =>
      _update(id, StaffModel.draftToJson(draft));

  @override
  Future<void> setActive(String id, {required bool isActive}) =>
      _update(id, {'is_active': isActive});

  @override
  Future<int> countUpcomingAppointments(String staffId) async {
    final rows = await adminRead(
      () => _client
          .from('appointment_segments')
          .select('appointment_id, appointments!inner(status)')
          .eq('staff_id', staffId)
          .gte('starts_at', DateTime.now().toUtc().toIso8601String())
          .inFilter('appointments.status', ['pending', 'confirmed']),
    );
    return rows.map((row) => row['appointment_id']).toSet().length;
  }

  Future<void> _update(String id, Map<String, dynamic> values) {
    return adminWrite(
      () => _client.from('staff').update(values).eq('id', id).select('id'),
    );
  }
}
