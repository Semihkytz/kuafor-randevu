import 'package:flutter_test/flutter_test.dart';
import 'package:kuafor_app/core/utils/clock_time.dart';
import 'package:kuafor_app/features/staff/domain/entities/break_entity.dart';
import 'package:kuafor_app/features/staff/domain/services/break_form_validator.dart';
import 'package:kuafor_app/features/staff/domain/services/staff_form_validator.dart';

void main() {
  group('ClockTime', () {
    test('ayraçlı ve ayraçsız saati okur', () {
      expect(ClockTime.normalize('9:00'), '09:00');
      expect(ClockTime.normalize('9.05'), '09:05');
      expect(ClockTime.normalize('900'), '09:00');
      expect(ClockTime.normalize(' 1830 '), '18:30');
      expect(ClockTime.normalize('24:00'), '24:00');
    });

    test('geçersiz saati reddeder', () {
      for (final input in ['', '9', '25:00', '24:01', '12:60', 'on iki']) {
        expect(ClockTime.parseMinutes(input), isNull, reason: input);
      }
    });

    test('veritabanı saatinden saniyeyi atar', () {
      expect(ClockTime.short('09:00:00'), '09:00');
      expect(ClockTime.short('09:00'), '09:00');
    });
  });

  group('StaffFormValidator', () {
    test('ad zorunlu, telefon isteğe bağlı', () {
      expect(StaffFormValidator.name('  '), isNotNull);
      expect(StaffFormValidator.name('Ali'), isNull);
      expect(StaffFormValidator.phone(''), isNull);
      expect(StaffFormValidator.phone('+90 (555) 123-45-67'), isNull);
      expect(StaffFormValidator.phone('arayın'), isNotNull);
      expect(StaffFormValidator.phone('1' * 21), isNotNull);
    });

    test('bitiş başlangıçtan sonra olmalı', () {
      String? end(String value) =>
          StaffFormValidator.endTime(value, startInput: '09:00');

      expect(end('09:00'), isNotNull);
      expect(end('08:00'), isNotNull);
      expect(end('abc'), isNotNull);
      expect(end('09:15'), isNull);
    });
  });

  group('BreakFormValidator', () {
    final today = DateTime(2030, 1, 7, 15);

    test('tarihi gün.ay.yıl okur', () {
      final expected = DateTime(2030, 2, 5);
      for (final input in ['05.02.2030', '5/2/2030', '05022030']) {
        expect(BreakFormValidator.parseDate(input), expected, reason: input);
      }
      expect(BreakFormValidator.formatDate(expected), '05.02.2030');
    });

    test('takvimde olmayan veya belirsiz tarihi reddeder', () {
      for (final input in ['31.02.2030', '1.13.2030', '522030', '2030-02-05']) {
        expect(BreakFormValidator.parseDate(input), isNull, reason: input);
      }
    });

    test('geçmiş tarih yalnızca değişmeden kalabilir', () {
      String? check(String input, {DateTime? original}) =>
          BreakFormValidator.date(input, today: today, original: original);

      expect(check('07.01.2030'), isNull); // bugün
      expect(check('06.01.2030'), isNotNull);
      expect(check('06.01.2030', original: DateTime(2030, 1, 6)), isNull);
      expect(check('05.01.2030', original: DateTime(2030, 1, 6)), isNotNull);
    });
  });

  group('BreakEntity', () {
    BreakEntity item(String id, {int? day, DateTime? date, String at = '10:00'}) =>
        BreakEntity(
          id: id, staffId: 'p', dayOfWeek: day, date: date,
          startTime: at, endTime: '23:00',
        );

    test('haftalıklar önce, gün ve saat sırasıyla', () {
      final sorted = [
        item('tarih-2', date: DateTime(2030, 3, 1)),
        item('sali', day: 2),
        item('tarih-1', date: DateTime(2030, 2, 1)),
        item('pzt-ogle', day: 1, at: '13:00'),
        item('pzt-sabah', day: 1, at: '09:00'),
      ]..sort(BreakEntity.compare);

      expect(sorted.map((b) => b.id),
          ['pzt-sabah', 'pzt-ogle', 'sali', 'tarih-1', 'tarih-2']);
    });

    test('yalnızca günü geçen tek seferlik mola geçmiştir', () {
      final today = DateTime(2030, 1, 7, 15);

      expect(item('a', date: DateTime(2030, 1, 6)).isPast(today), isTrue);
      expect(item('b', date: DateTime(2030, 1, 7)).isPast(today), isFalse);
      expect(item('c', day: 1).isPast(today), isFalse);
    });
  });
}
