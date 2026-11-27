import 'package:supabase_flutter/supabase_flutter.dart';
import '../../domain/entities/salon_entity.dart';
import '../../domain/repositories/i_salon_repository.dart';
import '../../domain/services/salon_availability.dart';
import '../models/salon_model.dart';

class SalonRepositoryImpl implements ISalonRepository {
  SalonRepositoryImpl(this._client);
  final SupabaseClient _client;

  @override
  Future<List<SalonEntity>> findSalons({
    GeoPoint? near,
    String? search,
  }) async {
    final text = search?.trim();
    // Uzaklık, sıralama ve ilk boş saat sunucuda hesaplanır; konum
    // saklanmaz.
    final response = await _client.rpc('find_available_salons', params: {
      'p_latitude': near?.latitude,
      'p_longitude': near?.longitude,
      'p_search': text == null || text.isEmpty ? null : text,
      'p_days': SalonAvailability.searchDays,
    });
    return _parse(response);
  }

  @override
  Future<SalonEntity?> getSalon(String slug) async {
    final response =
        await _client.rpc('get_salon', params: {'p_slug': slug});
    final salons = _parse(response);
    return salons.isEmpty ? null : salons.first;
  }

  List<SalonEntity> _parse(Object? response) => (response as List)
      .map((e) => SalonModel.fromJson(e as Map<String, dynamic>))
      .toList();
}
