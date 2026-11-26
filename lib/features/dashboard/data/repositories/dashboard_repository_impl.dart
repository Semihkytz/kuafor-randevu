import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../appointment/data/models/appointment_model.dart';
import '../../../appointment/domain/entities/appointment_entity.dart';
import '../../domain/repositories/i_dashboard_repository.dart';

class DashboardRepositoryImpl implements IDashboardRepository {
  DashboardRepositoryImpl(this._client);
  final SupabaseClient _client;

  static const _apptQuery =
      '*, services(name), appointment_segments(*, staff(name, role))';

  @override
  Future<List<AppointmentEntity>> getTodaysAppointments() async {
    final today = DateTime.now();
    final dayStart = DateTime(today.year, today.month, today.day);
    final dayEnd = dayStart.add(const Duration(days: 1));

    final response = await _client
        .from('appointments')
        .select(_apptQuery)
        .gte('created_at', dayStart.toUtc().toIso8601String())
        .lt('created_at', dayEnd.toUtc().toIso8601String())
        .order('created_at');

    return (response as List)
        .map((e) => AppointmentModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> updateAppointmentStatus({
    required String appointmentId,
    required AppointmentStatus status,
  }) async {
    await _client
        .from('appointments')
        .update({'status': status.name})
        .eq('id', appointmentId);
  }

  @override
  Future<void> blockSlot({
    required String staffId,
    required DateTime startsAt,
    required DateTime endsAt,
    String? reason,
  }) async {
    await _client.from('blocked_slots').insert({
      'staff_id': staffId,
      'starts_at': startsAt.toUtc().toIso8601String(),
      'ends_at': endsAt.toUtc().toIso8601String(),
      'reason': reason ?? 'Manuel blok',
    });
  }

  @override
  Stream<List<AppointmentEntity>> watchTodaysAppointments() {
    final today = DateTime.now();
    final dayStart = DateTime(today.year, today.month, today.day);
    final dayEnd = dayStart.add(const Duration(days: 1));

    return _client
        .from('appointments')
        .stream(primaryKey: ['id'])
        .map((rows) {
          // Filter today's appointments from the stream
          return rows
              .where((r) {
                final created = DateTime.tryParse(r['created_at'] ?? '');
                if (created == null) return false;
                return created.isAfter(dayStart) && created.isBefore(dayEnd);
              })
              .map((e) => AppointmentModel.fromJson(e))
              .toList();
        });
  }
}
