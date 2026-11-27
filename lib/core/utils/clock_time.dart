/// Gün içi saat metinleri. Uygulama 'HH:mm' kullanır; veritabanı 'HH:mm:ss'
/// döndürür.
class ClockTime {
  ClockTime._();

  /// '09:00', '9.00' ve '0900' kabul edilir: bazı telefonların sayı
  /// klavyesinde ':' yoktur.
  static final _input = RegExp(r'^(\d{1,2})[:.]?(\d{2})$');

  /// Gece yarısından itibaren dakika; geçersizse `null`. '24:00' gün sonudur.
  static int? parseMinutes(String? input) {
    final match = _input.firstMatch((input ?? '').trim());
    if (match == null) return null;
    final hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2)!);
    if (minute > 59) return null;
    final total = hour * 60 + minute;
    return total > 24 * 60 ? null : total;
  }

  static String format(int minutes) =>
      '${_two(minutes ~/ 60)}:${_two(minutes % 60)}';

  /// Doğrulanmış kullanıcı girdisini 'HH:mm' biçimine getirir.
  static String normalize(String input) => format(parseMinutes(input)!);

  /// Veritabanı değerinden saniyeyi atar.
  static String short(String value) => value.split(':').take(2).join(':');

  static String _two(int value) => value.toString().padLeft(2, '0');
}
