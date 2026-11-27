import '../../../service/domain/services/service_form_validator.dart';

/// Katalog formu kuralları. Fiyat sınırı veritabanındaki
/// `catalog_price_non_negative` ile aynı; asıl koruma veritabanındadır.
///
/// Her doğrulayıcı geçerliyse `null`, değilse hata mesajı döndürür.
class CatalogFormValidator {
  CatalogFormValidator._();

  static String? title(String? input) =>
      (input ?? '').trim().isEmpty ? 'Başlık gerekli' : null;

  /// Boş veya geçersizse `null`.
  static double? parsePrice(String? input) =>
      ServiceFormValidator.parsePrice(input);

  /// İsteğe bağlı; biçim hizmet fiyatıyla aynı.
  static String? price(String? input) {
    if ((input ?? '').trim().isEmpty) return null;
    return ServiceFormValidator.price(input);
  }

  /// İsteğe bağlı; tam bir web adresi olmalı.
  static String? imageUrl(String? input) {
    final text = (input ?? '').trim();
    if (text.isEmpty) return null;
    final uri = Uri.tryParse(text);
    final valid = uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty &&
        !text.contains(RegExp(r'\s'));
    return valid ? null : 'https:// ile başlayan bir adres girin';
  }

  /// Kuruşlar yuvarlanmaz: düzenleyip kaydetmek fiyatı değiştirmemeli.
  static String formatPrice(double price) {
    final whole = price == price.roundToDouble();
    return price.toStringAsFixed(whole ? 0 : 2).replaceAll('.', ',');
  }
}
