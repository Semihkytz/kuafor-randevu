import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/errors/failures.dart';
import '../models/appointment_model.dart';
import '../../domain/services/slot_calculator.dart';

abstract interface class AppointmentDataSource {
  /// Randevu segmentleri + manuel bloklar (iptal edilenler hariç).
  /// Kişisel veri döndürmeyen `get_busy_ranges` RPC'sini kullanır.
  Future<List<OccupiedRange>> getOccupiedRanges({
    required String staffId,
    required DateTime date,
  });

  Future<List<OccupiedRange>> getBreakRanges({
    required String staffId,
    required DateTime date,
  });

  Future<AppointmentModel> insertAppointment(
    Map<String, dynamic> appointmentData,
    List<Map<String, dynamic>> segmentsData,
  );

  Future<void> updateStatus(String appointmentId, String status);

  Future<void> insertBlockedSlot(Map<String, dynamic> data);
}

class SupabaseAppointmentDataSource implements AppointmentDataSource {
  SupabaseAppointmentDataSource(this._client);
  final SupabaseClient _client;

  @override
  Future<List<OccupiedRange>> getOccupiedRanges({
    required String staffId,
    required DateTime date,
  }) async {
    final dayStart = DateTime(date.year, date.month, date.day);
    final dayEnd = dayStart.add(const Duration(days: 1));

    final response = await _client.rpc('get_busy_ranges', params: {
      'p_staff_id': staffId,
      'p_day_start': dayStart.toUtc().toIso8601String(),
      'p_day_end': dayEnd.toUtc().toIso8601String(),
    });

    return (response as List)
        .map((e) => OccupiedRange(
              start: DateTime.parse(e['starts_at'] as String).toLocal(),
              end: DateTime.parse(e['ends_at'] as String).toLocal(),
            ))
        .toList();
  }

  @override
  Future<List<OccupiedRange>> getBreakRanges({
    required String staffId,
    required DateTime date,
  }) async {
    // Haftalık ve o güne özel molaları sunucu seçer (`008_salons.sql`).
    final response = await _client.rpc('get_staff_breaks', params: {
      'p_staff_id': staffId,
      'p_date': date.toIso8601String().substring(0, 10),
    });

    return (response as List)
        .map((e) {
          final startParts = (e['start_time'] as String).split(':');
          final endParts = (e['end_time'] as String).split(':');
          final start = DateTime(
            date.year, date.month, date.day,
            int.parse(startParts[0]), int.parse(startParts[1]),
          );
          final end = DateTime(
            date.year, date.month, date.day,
            int.parse(endParts[0]), int.parse(endParts[1]),
          );
          return OccupiedRange(start: start, end: end);
        })
        .toList();
  }

  @override
  Future<AppointmentModel> insertAppointment(
    Map<String, dynamic> appointmentData,
    List<Map<String, dynamic>> segmentsData,
  ) async {
    // Randevu + segmentler tek transaction'da, sunucu tarafında doğrulanarak
    // oluşturulur. Fiyat sunucuda services tablosundan alınır.
    final Object? response;
    try {
      response = await _client.rpc('book_appointment', params: {
        'p_service_id': appointmentData['service_id'],
        'p_customer_name': appointmentData['customer_name'],
        'p_customer_phone': appointmentData['customer_phone'],
        'p_notes': appointmentData['notes'],
        'p_segments': segmentsData,
      });
    } on PostgrestException catch (error) {
      throw bookingFailure(error);
    }

    return AppointmentModel.fromJson(
      Map<String, dynamic>.from(response as Map),
    );
  }

  /// `book_appointment()` mesajlarından saatin artık alınamadığını bildirenler.
  static const _slotMessages = {
    'Bu saat dolu, lütfen başka saat seçin',
    'Geçmiş bir saate randevu alınamaz',
    'Mesai saatleri dışında',
  };

  /// Veritabanı hatasını müşteriye gösterilebilecek hataya çevirir.
  /// `P0001`: fonksiyonun kendi Türkçe mesajı; `23P01`: çakışma kısıtı.
  @visibleForTesting
  static Failure bookingFailure(PostgrestException error) {
    if (error.code == '23P01' || _slotMessages.contains(error.message)) {
      return const SlotConflictFailure();
    }
    if (error.code == 'P0001') return ValidationFailure(error.message);
    return const ServerFailure(AppStrings.errorBooking);
  }

  @override
  Future<void> updateStatus(String appointmentId, String status) async {
    await _client
        .from('appointments')
        .update({'status': status})
        .eq('id', appointmentId);
  }

  @override
  Future<void> insertBlockedSlot(Map<String, dynamic> data) async {
    await _client.from('blocked_slots').insert(data);
  }
}
