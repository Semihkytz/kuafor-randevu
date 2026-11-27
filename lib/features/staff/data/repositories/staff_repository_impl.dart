import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../domain/entities/staff_entity.dart';
import '../../domain/repositories/i_staff_repository.dart';
import '../models/staff_model.dart';

class StaffRepositoryImpl implements IStaffRepository {
  StaffRepositoryImpl(this._client);
  final SupabaseClient _client;

  /// Personelin kendi kaydından okunan sütunlar. `phone`, `user_id` ve
  /// `is_admin` bilinçli olarak dışarıda.
  @visibleForTesting
  static const publicColumns =
      'id, name, role, avatar_url, working_start, working_end, is_active';

  @override
  Future<List<StaffEntity>> getActiveStaff(String salonId) async {
    // Müşteri personel tablosunu okuyamaz; fonksiyon yalnızca güvenli
    // sütunları, en eski kayıt önce döndürür (`008_salons.sql`).
    final response = await _client
        .rpc('get_salon_staff', params: {'p_salon_id': salonId});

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
        .select(publicColumns)
        .eq('user_id', userId)
        .eq('is_active', true)
        .maybeSingle();

    return row == null ? null : StaffModel.fromJson(row);
  }
}
