import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../appointment/domain/entities/appointment_entity.dart';
import '../../domain/usecases/block_slot.dart';
import '../../domain/usecases/get_todays_appointments.dart';
import '../../domain/usecases/update_appointment_status.dart';

// ── Events ────────────────────────────────────────────────────────────────────
sealed class DashboardEvent extends Equatable {
  const DashboardEvent();
  @override List<Object?> get props => [];
}

final class DashboardLoaded extends DashboardEvent {
  const DashboardLoaded();
}

final class AppointmentStatusUpdated extends DashboardEvent {
  const AppointmentStatusUpdated({
    required this.appointmentId,
    required this.status,
  });
  final String appointmentId;
  final AppointmentStatus status;
  @override List<Object?> get props => [appointmentId, status];
}

final class SlotBlocked extends DashboardEvent {
  const SlotBlocked({
    required this.staffId,
    required this.startsAt,
    String? reason,
  }) : _reason = reason;
  final String staffId;
  final DateTime startsAt;
  final String? _reason;
  String? get reason => _reason;
  @override List<Object?> get props => [staffId, startsAt];
}

// ── States ────────────────────────────────────────────────────────────────────
sealed class DashboardState extends Equatable {
  const DashboardState();
  @override List<Object?> get props => [];
}

final class DashboardInitial extends DashboardState {
  const DashboardInitial();
}

final class DashboardLoading extends DashboardState {
  const DashboardLoading();
}

final class DashboardData extends DashboardState {
  const DashboardData(this.appointments);
  final List<AppointmentEntity> appointments;
  @override List<Object?> get props => [appointments];
}

final class DashboardError extends DashboardState {
  const DashboardError(this.message);
  final String message;
  @override List<Object?> get props => [message];
}

// ── BLoC ──────────────────────────────────────────────────────────────────────
class DashboardBloc extends Bloc<DashboardEvent, DashboardState> {
  DashboardBloc(
    this._getTodaysAppointments,
    this._updateStatus,
    this._blockSlot,
  ) : super(const DashboardInitial()) {
    on<DashboardLoaded>(_onLoad);
    on<AppointmentStatusUpdated>(_onStatusUpdated);
    on<SlotBlocked>(_onSlotBlocked);
  }

  final GetTodaysAppointments _getTodaysAppointments;
  final UpdateAppointmentStatus _updateStatus;
  final BlockSlot _blockSlot;

  StreamSubscription<List<AppointmentEntity>>? _subscription;

  Future<void> _onLoad(
    DashboardLoaded event, Emitter<DashboardState> emit,
  ) async {
    emit(const DashboardLoading());
    try {
      final appointments = await _getTodaysAppointments();
      emit(DashboardData(appointments));

      // Start realtime stream
      await emit.forEach(
        _getTodaysAppointments.watch(),
        onData: (appts) => DashboardData(appts),
        onError: (e, _) => DashboardError(e.toString()),
      );
    } catch (e) {
      emit(DashboardError(e.toString()));
    }
  }

  Future<void> _onStatusUpdated(
    AppointmentStatusUpdated event,
    Emitter<DashboardState> emit,
  ) async {
    try {
      await _updateStatus(UpdateAppointmentStatusParams(
        appointmentId: event.appointmentId,
        status: event.status,
      ));
      // Reload
      add(const DashboardLoaded());
    } catch (e) {
      emit(DashboardError(e.toString()));
    }
  }

  Future<void> _onSlotBlocked(
    SlotBlocked event,
    Emitter<DashboardState> emit,
  ) async {
    try {
      final endsAt = event.startsAt.add(const Duration(minutes: 30));
      await _blockSlot(BlockSlotParams(
        staffId: event.staffId,
        startsAt: event.startsAt,
        endsAt: endsAt,
        reason: event.reason ?? 'Manuel blok',
      ));
    } catch (e) {
      emit(DashboardError(e.toString()));
    }
  }

  @override
  Future<void> close() {
    _subscription?.cancel();
    return super.close();
  }
}
