import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/supabase/admin_requests.dart';
import '../../../../core/utils/clock_time.dart';
import '../../domain/entities/owner_salon.dart';
import '../../domain/repositories/i_owner_salon_repository.dart';
import '../models/salon_model.dart';

class OwnerSalonRepositoryImpl implements IOwnerSalonRepository {
  OwnerSalonRepositoryImpl(this._client);
  final SupabaseClient _client;

  static const _columns = 'id, slug, name, city, district, address, phone, '
      'latitude, longitude, is_published, publish_requested_at';

  @override
  Future<OwnerSalon?> getMySalon() async {
    if (_client.auth.currentUser == null) return null;
    // RLS yalnızca kullanıcının kendi salonunu döndürür.
    final row = await adminRead(
      () => _client.from('salons').select(_columns).maybeSingle(),
    );
    if (row == null) return null;
    final SalonPublishStatus status;
    if (row['is_published'] == true) {
      status = SalonPublishStatus.published;
    } else if (row['publish_requested_at'] != null) {
      status = SalonPublishStatus.pending;
    } else {
      status = SalonPublishStatus.draft;
    }
    return OwnerSalon(salon: SalonModel.fromJson(row), status: status);
  }

  @override
  Future<String> register(SalonDraft draft) async {
    final rows = await adminRead(() => _client.rpc('register_salon', params: {
          'p_salon_name': draft.name.trim(),
          'p_owner_name': draft.ownerName.trim(),
          ..._place(draft),
          'p_working_start': ClockTime.normalize(draft.workingStart),
          'p_working_end': ClockTime.normalize(draft.workingEnd),
        }));
    return ((rows as List).single as Map<String, dynamic>)['slug'] as String;
  }

  @override
  Future<void> update(String salonId, SalonDraft draft) async {
    final place = _place(draft);
    await adminWrite(() => _client
        .from('salons')
        .update({
          'name': draft.name.trim(),
          for (final entry in place.entries)
            entry.key.substring(2): entry.value,
        })
        .eq('id', salonId)
        .select('id'));
  }

  @override
  Future<SalonPublishStatus> requestPublish() async {
    final result =
        await adminRead(() => _client.rpc('request_salon_publish'));
    return result == 'published'
        ? SalonPublishStatus.published
        : SalonPublishStatus.pending;
  }

  /// Boş metin veritabanına null gider.
  Map<String, Object?> _place(SalonDraft draft) {
    String? text(String value) => value.trim().isEmpty ? null : value.trim();
    return {
      'p_city': text(draft.city),
      'p_district': text(draft.district),
      'p_address': text(draft.address),
      'p_phone': text(draft.phone),
      'p_latitude': draft.location?.latitude,
      'p_longitude': draft.location?.longitude,
    };
  }
}
