import '../../../../core/utils/clock_time.dart';

/// Personel formu kuralları. Mesai sınırı veritabanındaki
/// `working_hours_valid` ile aynı; asıl koruma veritabanındadır.
///
/// Her doğrulayıcı geçerliyse `null`, değilse hata mesajı döndürür.
class StaffFormValidator {
  StaffFormValidator._();

  static const maxPhoneLength = 20;
  static final _phonePattern = RegExp(r'^[0-9+() .-]*$');

  static String? name(String? input) =>
      (input ?? '').trim().isEmpty ? 'Ad gerekli' : null;

  /// İsteğe bağlı.
  static String? phone(String? input) {
    final text = (input ?? '').trim();
    if (text.length > maxPhoneLength || !_phonePattern.hasMatch(text)) {
      return 'Geçerli bir telefon girin';
    }
    return null;
  }

  static String? startTime(String? input) =>
      ClockTime.parseMinutes(input) == null
          ? 'Saati SS:DD biçiminde girin'
          : null;

  /// Bitiş, başlangıçtan sonra olmalı.
  static String? endTime(String? input, {required String? startInput}) {
    final end = ClockTime.parseMinutes(input);
    if (end == null) return 'Saati SS:DD biçiminde girin';
    final start = ClockTime.parseMinutes(startInput);
    if (start != null && end <= start) {
      return 'Bitiş başlangıçtan sonra olmalı';
    }
    return null;
  }
}
