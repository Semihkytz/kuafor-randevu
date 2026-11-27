import 'package:supabase_flutter/supabase_flutter.dart';

import '../constants/app_strings.dart';
import '../errors/failures.dart';

/// Yönetim paneli isteklerinin ortak hata çevirisi.
Future<T> adminRead<T>(Future<T> Function() request) async {
  try {
    return await request();
  } on PostgrestException catch (e) {
    throw _toFailure(e);
  }
}

/// RLS, yetkisiz bir güncelleme veya silmeyi hata vermeden "0 satır" olarak
/// döndürür. İstek `.select()` ile bitmeli; dönen satır yoksa işlem
/// yapılmamıştır. Etkilenen satırları döndürür.
Future<List<Map<String, dynamic>>> adminWrite(
  Future<List<Map<String, dynamic>>> Function() request,
) async {
  final rows = await adminRead(request);
  if (rows.isEmpty) {
    throw const ServerFailure(AppStrings.adminWriteRejected);
  }
  return rows;
}

Failure _toFailure(PostgrestException e) {
  return switch (e.code) {
    // insufficient_privilege (RLS)
    '42501' => const ServerFailure(AppStrings.adminWriteRejected),
    // check_violation
    '23514' => const ValidationFailure(AppStrings.adminInvalidData),
    // P0001 dahil: veritabanındaki kuralın kendi mesajı (ör. son yönetici).
    _ => ServerFailure(e.message),
  };
}
