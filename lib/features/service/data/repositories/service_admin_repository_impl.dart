import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/supabase/admin_requests.dart';
import '../../domain/entities/service_draft.dart';
import '../../domain/entities/service_entity.dart';
import '../../domain/repositories/i_service_admin_repository.dart';
import '../models/service_model.dart';

class ServiceAdminRepositoryImpl implements IServiceAdminRepository {
  ServiceAdminRepositoryImpl(this._client);
  final SupabaseClient _client;

  @override
  Future<List<ServiceEntity>> getAllServices() async {
    final response = await adminRead(
      () => _client
          .from('services')
          .select()
          .order('display_order', ascending: true)
          .order('created_at', ascending: true),
    );
    return response.map(ServiceModel.fromJson).toList();
  }

  @override
  Future<void> createService(
    ServiceDraft draft, {
    required int displayOrder,
  }) {
    return adminWrite(
      () => _client.from('services').insert({
        ...ServiceModel.draftToJson(draft),
        'display_order': displayOrder,
      }).select('id'),
    );
  }

  @override
  Future<void> updateService(String id, ServiceDraft draft) =>
      _update(id, ServiceModel.draftToJson(draft));

  @override
  Future<void> setActive(String id, {required bool isActive}) =>
      _update(id, {'is_active': isActive});

  @override
  Future<void> setDisplayOrder(String id, int displayOrder) =>
      _update(id, {'display_order': displayOrder});

  Future<void> _update(String id, Map<String, dynamic> values) {
    return adminWrite(
      () => _client.from('services').update(values).eq('id', id).select('id'),
    );
  }
}
