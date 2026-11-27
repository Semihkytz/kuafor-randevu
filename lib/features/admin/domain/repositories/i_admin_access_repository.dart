abstract interface class IAdminAccessRepository {
  /// Giriş yapan kullanıcı aktif bir yönetici mi (veritabanı `is_admin()`).
  Future<bool> isAdmin();
}
