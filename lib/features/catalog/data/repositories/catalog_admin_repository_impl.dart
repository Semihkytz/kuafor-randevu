import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/supabase/admin_requests.dart';
import '../../domain/entities/catalog_item_draft.dart';
import '../../domain/entities/catalog_item_entity.dart';
import '../../domain/repositories/i_catalog_admin_repository.dart';
import '../models/catalog_item_model.dart';

class CatalogAdminRepositoryImpl implements ICatalogAdminRepository {
  CatalogAdminRepositoryImpl(this._client);
  final SupabaseClient _client;

  static const imageBucket = 'catalog-images';

  @override
  Future<List<CatalogItemEntity>> getAllItems() async {
    final response = await adminRead(
      () => _client
          .from('catalog_items')
          .select()
          .order('display_order', ascending: true)
          .order('created_at', ascending: true),
    );
    return response.map(CatalogItemModel.fromJson).toList();
  }

  @override
  Future<void> createItem(
    CatalogItemDraft draft, {
    required int displayOrder,
  }) {
    return adminWrite(
      () => _client.from('catalog_items').insert({
        ...CatalogItemModel.draftToJson(draft),
        'display_order': displayOrder,
      }).select('id'),
    );
  }

  @override
  Future<void> updateItem(
    String id,
    CatalogItemDraft draft, {
    int? displayOrder,
  }) {
    return _update(id, {
      ...CatalogItemModel.draftToJson(draft),
      if (displayOrder != null) 'display_order': displayOrder,
    });
  }

  @override
  Future<void> setVisible(String id, {required bool isVisible}) =>
      _update(id, {'is_visible': isVisible});

  @override
  Future<void> setDisplayOrder(String id, int displayOrder) =>
      _update(id, {'display_order': displayOrder});

  @override
  Future<bool> deleteItem(String id) async {
    // Önce kayıt: silme reddedilirse görsel yerinde kalmalı.
    final deleted = await adminWrite(
      () => _client
          .from('catalog_items')
          .delete()
          .eq('id', id)
          .select('image_url'),
    );
    return _removeImage(deleted.first['image_url'] as String?);
  }

  Future<void> _update(String id, Map<String, dynamic> values) {
    return adminWrite(
      () => _client
          .from('catalog_items')
          .update(values)
          .eq('id', id)
          .select('id'),
    );
  }

  /// Kayıt artık silindiği için hata fırlatmaz; `false` döner.
  Future<bool> _removeImage(String? url) async {
    try {
      final path = _objectPath(url);
      if (path == null) return true;

      // Adres elle girildiği için aynı dosyayı başka kayıt da kullanabilir.
      final others = await _client
          .from('catalog_items')
          .select('image_url')
          .not('image_url', 'is', null);
      if (others.any((r) => _objectPath(r['image_url'] as String?) == path)) {
        return true;
      }

      // Yetkisiz silme hata vermez, boş liste döner.
      final removed = await _client.storage.from(imageBucket).remove([path]);
      return removed.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Adres bu projenin `catalog-images` herkese açık adresiyse dosya yolu,
  /// değilse (dış adres, başka bucket) `null`.
  String? _objectPath(String? url) {
    final uri = url == null ? null : Uri.tryParse(url);
    if (uri == null) return null;
    final base = Uri.parse(
      _client.storage.from(imageBucket).getPublicUrl(''),
    );
    if (uri.scheme != base.scheme || uri.authority != base.authority) {
      return null;
    }
    final prefix = base.pathSegments.where((s) => s.isNotEmpty).toList();
    final segments = uri.pathSegments;
    if (segments.length <= prefix.length) return null;
    for (var i = 0; i < prefix.length; i++) {
      if (segments[i] != prefix[i]) return null;
    }
    final rest = segments.sublist(prefix.length);
    return rest.any((s) => s.isEmpty) ? null : rest.join('/');
  }
}
