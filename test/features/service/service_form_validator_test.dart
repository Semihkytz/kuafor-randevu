import 'package:flutter_test/flutter_test.dart';
import 'package:kuafor_app/features/service/domain/entities/service_entity.dart';
import 'package:kuafor_app/features/service/domain/services/service_form_validator.dart';

void main() {
  group('ad', () {
    test('boş veya sadece boşluk reddedilir', () {
      for (final input in [null, '', '   ']) {
        expect(ServiceFormValidator.name(input), isNotNull);
      }
      expect(ServiceFormValidator.name('Fön'), isNull);
    });
  });

  group('fiyat', () {
    test('tam ve kuruşlu değerleri okur (virgül veya nokta)', () {
      expect(ServiceFormValidator.parsePrice('0'), 0);
      expect(ServiceFormValidator.parsePrice(' 150 '), 150);
      expect(ServiceFormValidator.parsePrice('150,5'), 150.5);
      expect(ServiceFormValidator.parsePrice('150.75'), 150.75);
    });

    test('negatif, metin, binlik ayırıcı ve sınır dışı reddedilir', () {
      for (final input in [
        null, '', '-1', 'abc', '1.500', '1.500,00', '10,999', '123456789',
        'NaN', 'Infinity', '1e3',
      ]) {
        expect(ServiceFormValidator.price(input), isNotNull, reason: '$input');
      }
    });
  });

  group('süre', () {
    test('0\'dan büyük tam sayı olmalı', () {
      for (final input in [null, '', '0', '-5', '1,5', 'abc', '1441']) {
        expect(ServiceFormValidator.duration(input), isNotNull,
            reason: '$input');
      }
      expect(ServiceFormValidator.duration('45'), isNull);
      expect(ServiceFormValidator.duration('1440'), isNull);
    });
  });

  group('çırak süresi', () {
    String? check(String? input, {ServiceRole role = ServiceRole.both}) =>
        ServiceFormValidator.apprenticeDuration(
          input,
          role: role,
          totalInput: '45',
        );

    test('birleşik hizmette zorunlu ve toplamdan kısa', () {
      for (final input in [null, '', '0', '45', '60']) {
        expect(check(input), isNotNull, reason: '$input');
      }
      expect(check('44'), isNull);
    });

    test('tek rollü hizmette istenmez', () {
      expect(check(null, role: ServiceRole.master), isNull);
      expect(check('99', role: ServiceRole.apprentice), isNull);
    });
  });
}
