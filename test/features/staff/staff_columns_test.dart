import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kuafor_app/features/staff/data/models/staff_model.dart';
import 'package:kuafor_app/features/staff/data/repositories/staff_repository_impl.dart';

Set<String> _split(String columns) =>
    columns.split(',').map((c) => c.trim()).toSet();

void main() {
  final columns = _split(StaffRepositoryImpl.publicColumns);

  test('istemci gizli personel sütunlarını istemez', () {
    expect(columns.intersection({'phone', 'user_id', 'is_admin', '*'}), isEmpty);
  });

  // Listede olup anon'a verilmeyen tek bir sütun bile müşteri sorgusunu
  // tümden reddettirir.
  test('istenen her sütun 005 içinde anon rolüne verilmiş', () {
    final sql = File('supabase/migrations/005_admin.sql').readAsStringSync();
    final grant = RegExp(
      r'GRANT SELECT \(([^)]*)\) ON public\.staff TO anon;',
    ).firstMatch(sql);

    expect(grant, isNotNull);
    final granted = _split(grant!.group(1)!);
    expect(granted.containsAll(columns), isTrue);
    expect(granted, contains('created_at')); // sıralama için gerekli
    expect(granted.intersection({'phone', 'user_id', 'is_admin'}), isEmpty);
  });

  test('model telefon sütunu olmayan satırı okur', () {
    final staff = StaffModel.fromJson({
      'id': 'p1',
      'name': 'Ali',
      'role': 'apprentice',
      'avatar_url': null,
      'working_start': '09:00:00',
      'working_end': '20:00:00',
      'is_active': true,
    });

    expect(staff.phone, isNull);
    expect(staff.name, 'Ali');
  });
}
