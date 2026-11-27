import 'package:supabase_flutter/supabase_flutter.dart';
import '../../domain/entities/service_entity.dart';
import '../../domain/repositories/i_service_repository.dart';
import '../models/service_model.dart';

class ServiceRepositoryImpl implements IServiceRepository {
  ServiceRepositoryImpl(this._client);
  final SupabaseClient _client;

  @override
  Future<List<ServiceEntity>> getServices(String salonId) async {
    // Süzme ve sıralama sunucuda (`008_salons.sql`).
    final response = await _client
        .rpc('get_salon_services', params: {'p_salon_id': salonId});
    return (response as List)
        .map((e) => ServiceModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
