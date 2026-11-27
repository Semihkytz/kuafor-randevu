import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../appointment/domain/entities/appointment_entity.dart';
import '../../../staff/domain/entities/staff_entity.dart';
import '../../../staff/domain/repositories/i_staff_repository.dart';
import '../../domain/usecases/block_slot.dart';
import '../../domain/usecases/get_todays_appointments.dart';
import '../../domain/usecases/update_appointment_status.dart';

// ── Events ────────────────────────────────────────────────────────────────────
sealed class DashboardEvent extends Equatable {
  const DashboardEvent();
  @override List<Object?> get props => [];
}

/// İlk açılış ve "Tekrar Dene": personeli + listeyi yükler, canlı akışı başlatır.
final class DashboardLoaded extends DashboardEvent {
  const DashboardLoaded();
}

/// Yükleme göstergesi olmadan listeyi yeniden çeker.
final class DashboardRefreshed extends DashboardEvent {
  const DashboardRefreshed();
}

final class _DashboardUpdated extends DashboardEvent {
  const _DashboardUpdated(this.appointments);
  final List<AppointmentEntity> appointments;
  @override List<Object?> get props => [appointments];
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
  const DashboardData(this.appointments, {required this.staff});
  final List<AppointmentEntity> appointments;

  /// Giriş yapmış personel (blok işaretleme bu kişi adına yapılır).
  final StaffEntity staff;

  @override List<Object?> get props => [appointments, staff];
}

/// Giriş yapmış ama bir salona bağlı personel değil (yeni berber hesabı):
/// salon kurulumu önerilir.
final class DashboardNoSalon extends DashboardState {
  const DashboardNoSalon();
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
    this._staffRepository,
  ) : super(const DashboardInitial()) {
    on<DashboardLoaded>(_onLoad);
    on<DashboardRefreshed>(_onRefresh);
    on<_DashboardUpdated>(_onUpdated);
    on<AppointmentStatusUpdated>(_onStatusUpdated);
    on<SlotBlocked>(_onSlotBlocked);
  }

  final GetTodaysAppointments _getTodaysAppointments;
  final UpdateAppointmentStatus _updateStatus;
  final BlockSlot _blockSlot;
  final IStaffRepository _staffRepository;

  StaffEntity? _staff;
  StreamSubscription<List<AppointmentEntity>>? _subscription;

  Future<void> _onLoad(
    DashboardLoaded event, Emitter<DashboardState> emit,
  ) async {
    emit(const DashboardLoading());
    try {
      _staff ??= await _staffRepository.getCurrentStaff();
      final staff = _staff;
      if (staff == null) {
        emit(const DashboardNoSalon());
        return;
      }

      final appointments = await _getTodaysAppointments();
      emit(DashboardData(appointments, staff: staff));

      // Canlı akış yalnızca bir kez açılır; tekrar yüklemeler yeni abonelik açmaz.
      _subscription ??= _getTodaysAppointments.watch().listen(
            (appts) => add(_DashboardUpdated(appts)),
            onError: (_) {/* bağlantı kopması listeyi bozmasın */},
          );
    } catch (e) {
      emit(DashboardError(e.toString()));
    }
  }

  Future<void> _onRefresh(
    DashboardRefreshed event, Emitter<DashboardState> emit,
  ) async {
    final staff = _staff;
    if (staff == null) {
      add(const DashboardLoaded());
      return;
    }
    try {
      emit(DashboardData(await _getTodaysAppointments(), staff: staff));
    } catch (e) {
      emit(DashboardError(e.toString()));
    }
  }

  void _onUpdated(_DashboardUpdated event, Emitter<DashboardState> emit) {
    final staff = _staff;
    if (staff != null) emit(DashboardData(event.appointments, staff: staff));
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
      add(const DashboardRefreshed());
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
