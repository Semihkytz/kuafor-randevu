import 'package:supabase_flutter/supabase_flutter.dart';
import '../../domain/entities/service_entity.dart';
import '../../domain/repositories/i_service_repository.dart';
import '../models/service_model.dart';

class ServiceRepositoryImpl implements IServiceRepository {
  ServiceRepositoryImpl(this._client);
  final SupabaseClient _client;

  @override
  Future<List<ServiceEntity>> getServices() async {
    final response = await _client
        .from('services')
        .select()
        .eq('is_active', true)
        .order('display_order');
    return (response as List)
        .map((e) => ServiceModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<ServiceEntity?> getServiceById(String id) async {
    final response = await _client
        .from('services')
        .select()
        .eq('id', id)
        .maybeSingle();
    if (response == null) return null;
    return ServiceModel.fromJson(response);
  }
}
