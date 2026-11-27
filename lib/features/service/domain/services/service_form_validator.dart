import '../entities/service_entity.dart';

/// Hizmet formu kuralları. Veritabanı kısıtlarıyla (001, 005) aynı sınırlar;
/// asıl koruma veritabanındadır, burası anlaşılır hata mesajı içindir.
///
/// Her doğrulayıcı geçerliyse `null`, değilse hata mesajı döndürür.
class ServiceFormValidator {
  ServiceFormValidator._();

  /// Bir randevu aynı gün içinde bitmek zorunda.
  static const maxDurationMinutes = 24 * 60;

  /// En çok 8 tam, 2 ondalık basamak (`NUMERIC(10, 2)`). Binlik ayırıcı kabul
  /// edilmez: "1.500" sessizce 1,5 olmasın.
  static final _pricePattern = RegExp(r'^\d{1,8}([.,]\d{1,2})?$');
  static final _integerPattern = RegExp(r'^\d+$');

  static double? parsePrice(String? input) {
    final text = (input ?? '').trim();
    if (!_pricePattern.hasMatch(text)) return null;
    return double.parse(text.replaceAll(',', '.'));
  }

  static int? parseMinutes(String? input) {
    final text = (input ?? '').trim();
    if (!_integerPattern.hasMatch(text)) return null;
    return int.tryParse(text);
  }

  static String? name(String? input) =>
      (input ?? '').trim().isEmpty ? 'Hizmet adı gerekli' : null;

  static String? price(String? input) => parsePrice(input) == null
      ? 'Geçerli bir fiyat girin (ör. 150 veya 150,50)'
      : null;

  static String? duration(String? input) {
    final minutes = parseMinutes(input);
    if (minutes == null || minutes <= 0) {
      return 'Süre 0\'dan büyük tam sayı olmalı';
    }
    if (minutes > maxDurationMinutes) {
      return 'Süre en fazla $maxDurationMinutes dk olabilir';
    }
    return null;
  }

  /// Çırak süresi yalnızca "Usta + Çırak" hizmetinde istenir.
  static String? apprenticeDuration(
    String? input, {
    required ServiceRole role,
    required String? totalInput,
  }) {
    if (role != ServiceRole.both) return null;
    final minutes = parseMinutes(input);
    if (minutes == null || minutes <= 0) {
      return 'Çırak süresi gerekli (0\'dan büyük)';
    }
    final total = parseMinutes(totalInput);
    if (total != null && minutes >= total) {
      return 'Çırak süresi toplam süreden kısa olmalı';
    }
    return null;
  }
}
