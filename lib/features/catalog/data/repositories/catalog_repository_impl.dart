import 'package:supabase_flutter/supabase_flutter.dart';
import '../../domain/entities/catalog_item_entity.dart';
import '../../domain/repositories/i_catalog_repository.dart';
import '../models/catalog_item_model.dart';

class CatalogRepositoryImpl implements ICatalogRepository {
  CatalogRepositoryImpl(this._client);
  final SupabaseClient _client;

  @override
  Future<List<CatalogItemEntity>> getCatalogItems(String salonId) async {
    // Süzme ve sıralama sunucuda (`008_salons.sql`).
    final response = await _client
        .rpc('get_salon_catalog', params: {'p_salon_id': salonId});

    return (response as List)
        .map((e) => CatalogItemModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
