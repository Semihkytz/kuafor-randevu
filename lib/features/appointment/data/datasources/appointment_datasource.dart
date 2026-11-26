import 'package:supabase_flutter/supabase_flutter.dart';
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

  Future<List<AppointmentModel>> fetchTodaysAppointments();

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
    // day_of_week: 1=Monday, 7=Sunday (matching PostgreSQL ISODOW)
    final dayOfWeek = _isoDayOfWeek(date);

    final response = await _client
        .from('breaks')
        .select('start_time, end_time')
        .eq('staff_id', staffId)
        .or(
          'day_of_week.eq.$dayOfWeek,break_date.eq.${date.toIso8601String().substring(0, 10)}',
        );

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
    final response = await _client.rpc('book_appointment', params: {
      'p_service_id': appointmentData['service_id'],
      'p_customer_name': appointmentData['customer_name'],
      'p_customer_phone': appointmentData['customer_phone'],
      'p_notes': appointmentData['notes'],
      'p_segments': segmentsData,
    });

    return AppointmentModel.fromJson(
      Map<String, dynamic>.from(response as Map),
    );
  }

  @override
  Future<List<AppointmentModel>> fetchTodaysAppointments() async {
    final today = DateTime.now();
    final dayStart = DateTime(today.year, today.month, today.day);
    final dayEnd = dayStart.add(const Duration(days: 1));

    final response = await _client
        .from('appointments')
        .select(
          '*, services(name), appointment_segments(*, staff(name, role))',
        )
        .gte('created_at', dayStart.toUtc().toIso8601String())
        .lt('created_at', dayEnd.toUtc().toIso8601String())
        .order('created_at');

    return (response as List)
        .map((e) => AppointmentModel.fromJson(e as Map<String, dynamic>))
        .toList();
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

  int _isoDayOfWeek(DateTime date) {
    // Dart weekday: 1=Mon, 7=Sun — matches PostgreSQL ISODOW
    return date.weekday;
  }
}
