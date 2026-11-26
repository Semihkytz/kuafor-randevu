import 'package:supabase_flutter/supabase_flutter.dart';
import '../../domain/entities/catalog_item_entity.dart';
import '../../domain/repositories/i_catalog_repository.dart';
import '../models/catalog_item_model.dart';

class CatalogRepositoryImpl implements ICatalogRepository {
  CatalogRepositoryImpl(this._client);
  final SupabaseClient _client;

  @override
  Future<List<CatalogItemEntity>> getCatalogItems({
    CatalogCategory? category,
  }) async {
    var query = _client
        .from('catalog_items')
        .select()
        .eq('is_visible', true);

    if (category != null) {
      query = query.eq('category', category.name);
    }

    final response = await query.order('display_order');

    return (response as List)
        .map((e) => CatalogItemModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
