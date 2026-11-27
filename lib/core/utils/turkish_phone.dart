/// Türkiye cep telefonu. Sunucudaki `normalize_tr_mobile()` ile aynı kural.
abstract final class TurkishPhone {
  /// "0532 123 45 67", "+90 532 1234567", "5321234567" → "05321234567".
  /// Cep numarası değilse null.
  static String? normalize(String? input) {
    var digits = (input ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('90')) {
      digits = digits.substring(2);
    } else if (digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    return RegExp(r'^5\d{9}$').hasMatch(digits) ? '0$digits' : null;
  }

  /// "05321234567" → "0532 123 45 67".
  static String format(String normalized) => normalized.length == 11
      ? '${normalized.substring(0, 4)} ${normalized.substring(4, 7)} '
          '${normalized.substring(7, 9)} ${normalized.substring(9)}'
      : normalized;
}
