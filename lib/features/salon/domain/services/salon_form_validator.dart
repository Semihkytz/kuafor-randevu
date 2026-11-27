import '../../../../core/utils/clock_time.dart';

/// Salon formu kuralları; sunucudaki register_salon() ile aynı sınırlar.
/// Her fonksiyon hata metni ya da geçerliyse null döner.
abstract final class SalonFormValidator {
  static String? salonName(String? value) {
    final length = (value ?? '').trim().length;
    return length < 2 || length > 80 ? 'Salon adı 2-80 karakter olmalı' : null;
  }

  static String? ownerName(String? value) {
    final length = (value ?? '').trim().length;
    return length < 2 || length > 80 ? 'Adınız 2-80 karakter olmalı' : null;
  }

  static String? place(String? value) =>
      (value ?? '').trim().length > 80 ? 'En fazla 80 karakter' : null;

  static String? address(String? value) =>
      (value ?? '').trim().length > 200 ? 'En fazla 200 karakter' : null;

  /// İsteğe bağlı; yazılırsa en az 10 rakam.
  static String? phone(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return null;
    final digits = text.replaceAll(RegExp(r'\D'), '').length;
    return digits < 10 || text.length > 40 ? 'Geçerli bir telefon yazın' : null;
  }

  static String? time(String? value) =>
      ClockTime.parseMinutes(value) == null ? 'Saat 09:00 biçiminde olmalı' : null;

  /// Bitiş başlangıçtan sonra olmalı.
  static String? workingEnd(String? start, String? end) {
    final error = time(end);
    if (error != null) return error;
    final from = ClockTime.parseMinutes(start);
    final to = ClockTime.parseMinutes(end)!;
    return from != null && to <= from ? 'Bitiş başlangıçtan sonra olmalı' : null;
  }
}
