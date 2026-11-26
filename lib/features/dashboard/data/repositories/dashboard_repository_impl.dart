import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../appointment/data/models/appointment_model.dart';
import '../../../appointment/domain/entities/appointment_entity.dart';
import '../../domain/repositories/i_dashboard_repository.dart';

class DashboardRepositoryImpl implements IDashboardRepository {
  DashboardRepositoryImpl(this._client);
  final SupabaseClient _client;

  /// `!inner`: sadece bugüne düşen segmenti olan randevular döner.
  static const _apptQuery =
      '*, services(name), appointment_segments!inner(*, staff(name, role))';

  @override
  Future<List<AppointmentEntity>> getTodaysAppointments() async {
    // "Bugün" her çağrıda yeniden hesaplanır — uygulama gece yarısını
    // açık geçirirse ertesi günün listesi gelir.
    final now = DateTime.now();
    final dayStart = DateTime(now.year, now.month, now.day);
    final dayEnd = dayStart.add(const Duration(days: 1));

    // Randevunun oluşturulduğu güne değil, gerçekleşeceği saate göre süz.
    final response = await _client
        .from('appointments')
        .select(_apptQuery)
        .gte('appointment_segments.starts_at', dayStart.toUtc().toIso8601String())
        .lt('appointment_segments.starts_at', dayEnd.toUtc().toIso8601String());

    final appointments = (response as List)
        .map((e) => AppointmentModel.fromJson(e as Map<String, dynamic>))
        .where((a) => a.segments.isNotEmpty)
        .toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));

    return appointments;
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

  /// Randevu veya segment tablosunda bir değişiklik olduğunda günün
  /// listesini baştan çeker. Realtime satırları ilişkili tabloları
  /// (hizmet adı, segmentler) içermediği için doğrudan kullanılmaz.
  @override
  Stream<List<AppointmentEntity>> watchTodaysAppointments() {
    RealtimeChannel? channel;
    late final StreamController<void> changes;

    changes = StreamController<void>(
      onListen: () {
        void onChange(PostgresChangePayload _) {
          if (!changes.isClosed) changes.add(null);
        }

        channel = _client
            .channel('dashboard-appointments')
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'appointments',
              callback: onChange,
            )
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'appointment_segments',
              callback: onChange,
            )
            .subscribe();
      },
      onCancel: () async {
        final c = channel;
        if (c != null) await _client.removeChannel(c);
        await changes.close();
      },
    );

    return changes.stream
        .transform(_debounce(const Duration(milliseconds: 300)))
        .asyncMap((_) => getTodaysAppointments());
  }

  /// Tek randevu birkaç satır değişikliği üretir (randevu + segmentler);
  /// bunları tek yenilemede birleştirir.
  static StreamTransformer<void, void> _debounce(Duration wait) {
    return StreamTransformer<void, void>.fromBind((input) {
      Timer? timer;
      late final StreamController<void> out;
      StreamSubscription<void>? sub;
      out = StreamController<void>(
        onListen: () {
          sub = input.listen(
            (_) {
              timer?.cancel();
              timer = Timer(wait, () => out.add(null));
            },
            onError: out.addError,
            onDone: () {
              timer?.cancel();
              out.close();
            },
          );
        },
        onCancel: () {
          timer?.cancel();
          return sub?.cancel();
        },
      );
      return out.stream;
    });
  }
}
