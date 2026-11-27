/// Müşteri tarafı adresleri.
library;

String salonPath(String slug) => '/s/${Uri.encodeComponent(slug)}';

/// [style]: katalogdan seçilen model adı. [date]: takvimde seçili gelecek
/// gün (ör. listedeki ilk boş saatin günü), `tarih=2026-11-27`.
String bookingPath(String slug, {String? style, DateTime? date}) {
  final query = {
    if (style != null) 'model': style,
    if (date != null) 'tarih': formatBookingDate(date),
  };
  return Uri(
    path: '${salonPath(slug)}/book',
    queryParameters: query.isEmpty ? null : query,
  ).toString();
}

String formatBookingDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// Randevu takviminin gösterdiği en uzak gün (bugünden itibaren).
const bookingCalendarDays = 60;

/// `tarih` değerini okur; geçersizse, [today]'den önceyse veya takvimin
/// dışındaysa null.
DateTime? parseBookingDate(String? text, {DateTime? today}) {
  if (text == null) return null;
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(text);
  if (match == null) return null;
  final year = int.parse(match[1]!);
  final month = int.parse(match[2]!);
  final day = int.parse(match[3]!);
  final date = DateTime(year, month, day);
  // 2026-02-31 gibi taşan tarihler reddedilir.
  if (date.month != month || date.day != day) return null;
  final now = today ?? DateTime.now();
  final first = DateTime(now.year, now.month, now.day);
  final last = DateTime(now.year, now.month, now.day + bookingCalendarDays);
  if (date.isBefore(first) || date.isAfter(last)) return null;
  return date;
}
