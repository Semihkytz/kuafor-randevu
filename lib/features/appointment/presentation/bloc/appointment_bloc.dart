import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../service/domain/entities/service_entity.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../staff/domain/entities/staff_entity.dart';
import '../../../staff/domain/repositories/i_staff_repository.dart';
import '../../domain/entities/appointment_entity.dart';
import '../../domain/entities/time_slot_entity.dart';
import '../../domain/repositories/i_appointment_repository.dart';
import '../../domain/usecases/create_appointment.dart';
import '../../domain/usecases/get_available_slots.dart';

// ── Events ────────────────────────────────────────────────────────────────────
sealed class AppointmentEvent extends Equatable {
  const AppointmentEvent();
  @override List<Object?> get props => [];
}

final class ServiceSelected extends AppointmentEvent {
  const ServiceSelected(this.service);
  final ServiceEntity service;
  @override List<Object?> get props => [service];
}

final class DateSelected extends AppointmentEvent {
  const DateSelected(this.date);
  final DateTime date;
  @override List<Object?> get props => [date];
}

final class SlotSelected extends AppointmentEvent {
  const SlotSelected(this.slot);
  final TimeSlotEntity slot;
  @override List<Object?> get props => [slot];
}

final class CustomerInfoSubmitted extends AppointmentEvent {
  const CustomerInfoSubmitted({required this.name, this.phone, this.notes});
  final String name;
  final String? phone;
  final String? notes;
  @override List<Object?> get props => [name, phone];
}

final class AppointmentSubmitted extends AppointmentEvent {
  const AppointmentSubmitted();
}

final class AppointmentReset extends AppointmentEvent {
  const AppointmentReset();
}

// ── States ────────────────────────────────────────────────────────────────────
sealed class AppointmentState extends Equatable {
  const AppointmentState();
  @override List<Object?> get props => [];
}

final class AppointmentInitial extends AppointmentState {
  const AppointmentInitial();
}

final class AppointmentInProgress extends AppointmentState {
  const AppointmentInProgress({
    this.service,
    this.date,
    this.slot,
    this.customerName,
    this.customerPhone,
    this.slots = const [],
    this.slotsLoading = false,
    this.step = 0,
  });

  final ServiceEntity? service;
  final DateTime? date;
  final TimeSlotEntity? slot;
  final String? customerName;
  final String? customerPhone;
  final List<TimeSlotEntity> slots;
  final bool slotsLoading;
  final int step;

  AppointmentInProgress copyWith({
    ServiceEntity? service,
    DateTime? date,
    TimeSlotEntity? slot,
    String? customerName,
    String? customerPhone,
    List<TimeSlotEntity>? slots,
    bool? slotsLoading,
    int? step,
  }) {
    return AppointmentInProgress(
      service: service ?? this.service,
      date: date ?? this.date,
      slot: slot ?? this.slot,
      customerName: customerName ?? this.customerName,
      customerPhone: customerPhone ?? this.customerPhone,
      slots: slots ?? this.slots,
      slotsLoading: slotsLoading ?? this.slotsLoading,
      step: step ?? this.step,
    );
  }

  @override
  List<Object?> get props => [
    service, date, slot, customerName, slots, slotsLoading, step,
  ];
}

final class AppointmentSubmitting extends AppointmentState {
  const AppointmentSubmitting();
}

final class AppointmentSuccess extends AppointmentState {
  const AppointmentSuccess(this.appointment);
  final AppointmentEntity appointment;
  @override List<Object?> get props => [appointment];
}

final class AppointmentFailure extends AppointmentState {
  const AppointmentFailure(this.message);
  final String message;
  @override List<Object?> get props => [message];
}

// ── BLoC ──────────────────────────────────────────────────────────────────────
class AppointmentBloc extends Bloc<AppointmentEvent, AppointmentState> {
  AppointmentBloc(this._getSlots, this._createAppointment, this._staffRepository)
      : super(const AppointmentInitial()) {
    on<ServiceSelected>(_onServiceSelected);
    on<DateSelected>(_onDateSelected);
    on<SlotSelected>(_onSlotSelected);
    on<CustomerInfoSubmitted>(_onCustomerInfoSubmitted);
    on<AppointmentSubmitted>(_onAppointmentSubmitted);
    on<AppointmentReset>(_onReset);
  }

  final GetAvailableSlots _getSlots;
  final CreateAppointment _createAppointment;
  final IStaffRepository _staffRepository;

  // Personel veritabanından bir kez yüklenir. Şimdilik ilk aktif usta ve
  // ilk aktif çırak kullanılır (müşteriye usta seçtirme ayrı bir özellik).
  bool _staffLoaded = false;
  StaffEntity? _master;
  StaffEntity? _apprentice;

  Future<void> _ensureStaff() async {
    if (_staffLoaded) return;
    final staff = await _staffRepository.getActiveStaff();
    _master = staff.where((s) => s.role == StaffRole.master).firstOrNull;
    _apprentice =
        staff.where((s) => s.role == StaffRole.apprentice).firstOrNull;
    _staffLoaded = true;
  }

  StaffEntity? _apprenticeFor(ServiceEntity service) =>
      service.assignedRole == ServiceRole.master ? null : _apprentice;

  void _onServiceSelected(
    ServiceSelected event, Emitter<AppointmentState> emit,
  ) {
    final current = state is AppointmentInProgress
        ? state as AppointmentInProgress
        : const AppointmentInProgress();
    emit(current.copyWith(service: event.service, step: 1, slots: [], slot: null));
  }

  Future<void> _onDateSelected(
    DateSelected event, Emitter<AppointmentState> emit,
  ) async {
    if (state is! AppointmentInProgress) return;
    final current = state as AppointmentInProgress;
    if (current.service == null) return;

    emit(current.copyWith(date: event.date, slotsLoading: true, slots: [], slot: null, step: 2));

    try {
      await _ensureStaff();
      final master = _master;
      if (master == null) {
        emit(const AppointmentFailure(AppStrings.noStaffAvailable));
        return;
      }

      final slots = await _getSlots(GetAvailableSlotsParams(
        serviceId: current.service!.id,
        date: event.date,
        master: master,
        apprentice: _apprenticeFor(current.service!),
      ));
      emit(current.copyWith(
        date: event.date, slots: slots,
        slotsLoading: false, step: 2,
      ));
    } catch (e) {
      emit(AppointmentFailure(e.toString()));
    }
  }

  void _onSlotSelected(SlotSelected event, Emitter<AppointmentState> emit) {
    if (state is! AppointmentInProgress) return;
    final current = state as AppointmentInProgress;
    emit(current.copyWith(slot: event.slot, step: 3));
  }

  void _onCustomerInfoSubmitted(
    CustomerInfoSubmitted event, Emitter<AppointmentState> emit,
  ) {
    if (state is! AppointmentInProgress) return;
    final current = state as AppointmentInProgress;
    emit(current.copyWith(
      customerName: event.name,
      customerPhone: event.phone,
      step: 4,
    ));
  }

  Future<void> _onAppointmentSubmitted(
    AppointmentSubmitted event, Emitter<AppointmentState> emit,
  ) async {
    if (state is! AppointmentInProgress) return;
    final current = state as AppointmentInProgress;
    if (current.service == null ||
        current.slot == null ||
        current.customerName == null) return;

    final master = _master;
    if (master == null) {
      emit(const AppointmentFailure(AppStrings.noStaffAvailable));
      return;
    }

    emit(const AppointmentSubmitting());

    try {
      final appt = await _createAppointment(CreateAppointmentParams(
        service: current.service!,
        slot: current.slot!,
        customerName: current.customerName!,
        customerPhone: current.customerPhone,
        master: master,
        apprentice: _apprenticeFor(current.service!),
      ));
      emit(AppointmentSuccess(appt));
    } catch (e) {
      emit(AppointmentFailure(e.toString()));
    }
  }

  void _onReset(AppointmentReset event, Emitter<AppointmentState> emit) {
    emit(const AppointmentInitial());
  }
}
