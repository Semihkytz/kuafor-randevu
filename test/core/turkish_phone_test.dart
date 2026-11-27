import 'package:flutter_test/flutter_test.dart';
import 'package:kuafor_app/core/utils/turkish_phone.dart';

void main() {
  test('farklı yazımlar aynı cep numarasına çevrilir', () {
    for (final input in [
      '0532 111 22 33',
      '05321112233',
      '5321112233',
      '+90 532 111 22 33',
      '90 (532) 111-22-33',
    ]) {
      expect(TurkishPhone.normalize(input), '05321112233', reason: input);
    }
  });

  test('cep numarası olmayan reddedilir', () {
    for (final input in [
      null, '', '0212 555 11 22', '0532 111 22', '0532 111 22 334', 'abc',
    ]) {
      expect(TurkishPhone.normalize(input), isNull, reason: '$input');
    }
  });

  test('okunur biçim', () {
    expect(TurkishPhone.format('05321112233'), '0532 111 22 33');
  });
}
