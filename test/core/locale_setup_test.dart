import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:kuafor_app/core/utils/locale_setup.dart';

/// Randevu onayı ve günlük akış Türkçe tarih biçimler.
void main() {
  String format() =>
      DateFormat('d MMMM y, EEEE', 'tr_TR').format(DateTime(2030, 1, 7));

  // Sıra önemli: yerel veri bir kez yüklenince geri alınamaz.
  test('yerel veri yüklenmeden Türkçe tarih biçimlenemez', () {
    expect(format, throwsA(anything));
  });

  test('initLocales sonrası Türkçe tarih biçimlenir', () async {
    await initLocales();
    expect(format(), '7 Ocak 2030, Pazartesi');
  });
}
