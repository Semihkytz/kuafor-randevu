import '../entities/owner_salon.dart';

/// Berberin kendi salonu: kurma, düzenleme, yayına alma başvurusu.
/// Hatalar `Failure` olarak gelir (mesajı kullanıcıya gösterilebilir).
abstract interface class IOwnerSalonRepository {
  /// Giriş yapan kullanıcının salonu; salonu yoksa null.
  Future<OwnerSalon?> getMySalon();

  /// Salonu taslak olarak kurar; adresini (slug) döner.
  Future<String> register(SalonDraft draft);

  /// Ad, adres, telefon ve konumu günceller.
  Future<void> update(String salonId, SalonDraft draft);

  /// Yayına alma başvurusu. Eksik varsa hata verir.
  Future<SalonPublishStatus> requestPublish();
}
