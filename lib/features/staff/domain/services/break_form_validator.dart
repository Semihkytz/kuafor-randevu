/// Mola formunun tarih kuralları. Saat kuralları personel mesaisiyle aynıdır
/// (bkz. `StaffFormValidator.startTime` / `endTime`).
class BreakFormValidator {
  BreakFormValidator._();

  /// '07.01.2030', '7/1/2030' veya '07012030'.
  static final _separated =
      RegExp(r'^(\d{1,2})[./-](\d{1,2})[./-](\d{4})$');
  static final _digits = RegExp(r'^(\d{2})(\d{2})(\d{4})$');

  /// Gün.ay.yıl; takvimde olmayan tarih (31.02) geçersizdir.
  static DateTime? parseDate(String? input) {
    final text = (input ?? '').trim();
    final match = _separated.firstMatch(text) ?? _digits.firstMatch(text);
    if (match == null) return null;
    final day = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final year = int.parse(match.group(3)!);
    final date = DateTime(year, month, day);
    final exists =
        date.year == year && date.month == month && date.day == day;
    return exists ? date : null;
  }

  static String formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}.'
      '${date.month.toString().padLeft(2, '0')}.${date.year}';

  /// Geçmiş tarih girilemez (yıl hatası sessizce etkisiz mola olmasın).
  /// Kayıtlı bir molanın değişmeyen tarihi ([original]) kabul edilir.
  static String? date(
    String? input, {
    required DateTime today,
    DateTime? original,
  }) {
    final date = parseDate(input);
    if (date == null) return 'Tarihi GG.AA.YYYY biçiminde girin';
    final startOfToday = DateTime(today.year, today.month, today.day);
    if (date.isBefore(startOfToday) && date != original) {
      return 'Geçmiş bir tarih girilemez';
    }
    return null;
  }
}
