import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/repositories/i_admin_access_repository.dart';

class AdminAccessRepositoryImpl implements IAdminAccessRepository {
  AdminAccessRepositoryImpl(this._client);
  final SupabaseClient _client;

  @override
  Future<bool> isAdmin() async {
    final result = await _client.rpc('is_admin');
    return result == true;
  }
}
