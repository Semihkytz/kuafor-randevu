import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../service/domain/entities/service_entity.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/errors/failures.dart';
import '../../../staff/domain/entities/staff_entity.dart';
import '../../../staff/domain/repositories/i_staff_repository.dart';
import '../../../staff/domain/services/booking_staff.dart';
import '../../domain/entities/appointment_entity.dart';
import '../../domain/entities/time_slot_entity.dart';
import '../../domain/repositories/i_appointment_repository.dart';
import '../../domain/usecases/create_appointment.dart';
import '../../domain/usecases/get_available_slots.dart';

/// Randevu ekranı açılırken önceden seçilenler (katalogdaki model,
/// listedeki ilk boş saatin günü).
typedef BookingPrefill = ({String? styleName, DateTime? date});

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

/// Tarih seçimi; saatler yüklenemezse "Tekrar Dene" de bunu gönderir.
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
  const CustomerInfoSubmitted({required this.name, this.phone});
  final String name;
  final String? phone;
  @override List<Object?> get props => [name, phone];
}

final class AppointmentSubmitted extends AppointmentEvent {
  const AppointmentSubmitted();
}

/// Bir önceki adıma döner; seçimler korunur.
final class StepBack extends AppointmentEvent {
  const StepBack();
}

// ── States ────────────────────────────────────────────────────────────────────
sealed class AppointmentState extends Equatable {
  const AppointmentState();
  @override List<Object?> get props => [];
}

/// Adımlar: 0 hizmet, 1 tarih, 2 saat, 3 bilgiler, 4 onay.
final class AppointmentInProgress extends AppointmentState {
  const AppointmentInProgress({
    this.service,
    this.date,
    this.slot,
    this.customerName,
    this.customerPhone,
    this.styleName,
    this.slots = const [],
    this.slotsLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.step = 0,
  });

  final ServiceEntity? service;
  final DateTime? date;
  final TimeSlotEntity? slot;
  final String? customerName;
  final String? customerPhone;

  /// Katalogdan seçilen model; randevu notu olarak gönderilir.
  final String? styleName;
  final List<TimeSlotEntity> slots;
  final bool slotsLoading;
  final bool isSubmitting;
  final String? errorMessage;
  final int step;

  /// Boşaltılabilen alanlar fonksiyonla verilir. Hata mesajı verilmezse
  /// silinir: her yeni adım temiz başlar.
  AppointmentInProgress copyWith({
    ServiceEntity? service,
    DateTime? Function()? date,
    TimeSlotEntity? Function()? slot,
    String? customerName,
    String? Function()? customerPhone,
    List<TimeSlotEntity>? slots,
    bool? slotsLoading,
    bool? isSubmitting,
    String? errorMessage,
    int? step,
  }) {
    return AppointmentInProgress(
      service: service ?? this.service,
      date: date != null ? date() : this.date,
      slot: slot != null ? slot() : this.slot,
      customerName: customerName ?? this.customerName,
      customerPhone:
          customerPhone != null ? customerPhone() : this.customerPhone,
      styleName: styleName,
      slots: slots ?? this.slots,
      slotsLoading: slotsLoading ?? this.slotsLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: errorMessage,
      step: step ?? this.step,
    );
  }

  @override
  List<Object?> get props => [
    service, date, slot, customerName, customerPhone, styleName, slots,
    slotsLoading, isSubmitting, errorMessage, step,
  ];
}

final class AppointmentSuccess extends AppointmentState {
  const AppointmentSuccess(this.appointment);
  final AppointmentEntity appointment;
  @override List<Object?> get props => [appointment];
}

// ── BLoC ──────────────────────────────────────────────────────────────────────
class AppointmentBloc extends Bloc<AppointmentEvent, AppointmentState> {
  AppointmentBloc(
    this._getSlots,
    this._createAppointment,
    this._staffRepository, {
    required this.salonId,
    String? styleName,
    DateTime? initialDate,
  }) : super(AppointmentInProgress(
          styleName: styleName,
          // Takvimde önceden seçili gün; saatler hizmet seçilip gün
          // onaylanınca yüklenir.
          date: initialDate == null
              ? null
              : DateTime(
                  initialDate.year, initialDate.month, initialDate.day),
        )) {
    on<ServiceSelected>(_onServiceSelected);
    on<DateSelected>(_onDateSelected);
    on<SlotSelected>(_onSlotSelected);
    on<CustomerInfoSubmitted>(_onCustomerInfoSubmitted);
    on<AppointmentSubmitted>(_onAppointmentSubmitted);
    on<StepBack>(_onStepBack);
  }

  final GetAvailableSlots _getSlots;
  final CreateAppointment _createAppointment;
  final IStaffRepository _staffRepository;
  final String salonId;

  // Personel veritabanından yüklenir; kimin randevu alacağını
  // [BookingStaff] belirler.
  BookingStaff? _staff;

  /// Geç gelen eski saat yanıtlarını ayırmak için.
  int _slotRequest = 0;

  Future<BookingStaff> _ensureStaff() async => _staff ??=
      BookingStaff.from(await _staffRepository.getActiveStaff(salonId));

  StaffEntity? _apprenticeFor(ServiceEntity service) =>
      service.assignedRole == ServiceRole.master ? null : _staff?.apprentice;

  /// Devam eden bir gönderim varken hiçbir şey değiştirilemez.
  AppointmentInProgress? get _editable {
    final current = state;
    return current is AppointmentInProgress && !current.isSubmitting
        ? current
        : null;
  }

  void _onServiceSelected(
    ServiceSelected event, Emitter<AppointmentState> emit,
  ) {
    final current = _editable;
    if (current == null) return;
    _slotRequest++;
    // Başka hizmetin saatleri geçerli değil.
    emit(current.copyWith(
      service: event.service,
      slot: () => null,
      slots: const [],
      slotsLoading: false,
      step: 1,
    ));
  }

  Future<void> _onDateSelected(
    DateSelected event, Emitter<AppointmentState> emit,
  ) async {
    final current = _editable;
    if (current == null || current.service == null) return;

    // Takvim UTC gece yarısı verir; salonun yerel günü kullanılır.
    final date =
        DateTime(event.date.year, event.date.month, event.date.day);
    await _loadSlots(
      current.copyWith(date: () => date, slot: () => null, step: 2),
      emit,
    );
  }

  /// [base] durumundaki hizmet ve tarih için saatleri yükler. [message],
  /// yükleme bittikten sonra da ekranda kalır.
  Future<void> _loadSlots(
    AppointmentInProgress base,
    Emitter<AppointmentState> emit, {
    String? message,
  }) async {
    final request = ++_slotRequest;
    emit(base.copyWith(
      slots: const [], slotsLoading: true, errorMessage: message,
    ));

    List<TimeSlotEntity> slots = const [];
    var error = message;
    try {
      final master = (await _ensureStaff()).master;
      if (master == null) {
        _staff = null;
        error = AppStrings.noStaffAvailable;
      } else {
        slots = await _getSlots(GetAvailableSlotsParams(
          service: base.service!,
          date: base.date!,
          master: master,
          apprentice: _apprenticeFor(base.service!),
        ));
      }
    } catch (_) {
      error = AppStrings.slotsFailed;
    }

    // Kullanıcı bu arada geri döndüyse veya başka seçim yaptıysa yanıt atılır.
    final latest = state;
    if (request != _slotRequest || latest is! AppointmentInProgress) return;
    emit(latest.copyWith(
      slots: slots, slotsLoading: false, errorMessage: error,
    ));
  }

  void _onSlotSelected(SlotSelected event, Emitter<AppointmentState> emit) {
    final current = _editable;
    if (current == null) return;
    emit(current.copyWith(slot: () => event.slot, step: 3));
  }

  void _onCustomerInfoSubmitted(
    CustomerInfoSubmitted event, Emitter<AppointmentState> emit,
  ) {
    final current = _editable;
    if (current == null) return;
    emit(current.copyWith(
      customerName: event.name,
      customerPhone: () => event.phone,
      step: 4,
    ));
  }

  Future<void> _onAppointmentSubmitted(
    AppointmentSubmitted event, Emitter<AppointmentState> emit,
  ) async {
    final current = _editable;
    if (current == null ||
        current.service == null ||
        current.slot == null ||
        current.customerName == null) {
      return;
    }

    emit(current.copyWith(isSubmitting: true));

    try {
      final master = (await _ensureStaff()).master;
      if (master == null) {
        _staff = null;
        emit(current.copyWith(errorMessage: AppStrings.noStaffAvailable));
        return;
      }
      final appt = await _createAppointment(CreateAppointmentParams(
        service: current.service!,
        slot: current.slot!,
        customerName: current.customerName!,
        customerPhone: current.customerPhone,
        notes: current.styleName == null
            ? null
            : AppStrings.styleNote(current.styleName!),
        master: master,
        apprentice: _apprenticeFor(current.service!),
      ));
      emit(AppointmentSuccess(appt));
    } on SlotConflictFailure catch (failure) {
      // Saat artık alınamıyor: güncel saatlerle saat adımına dönülür.
      await _loadSlots(
        current.copyWith(slot: () => null, step: 2),
        emit,
        message: failure.message,
      );
    } catch (error) {
      // Personel listesi değişmiş olabilir; sonraki denemede yeniden okunur.
      _staff = null;
      emit(current.copyWith(
        errorMessage:
            error is Failure ? error.message : AppStrings.errorBooking,
      ));
    }
  }

  void _onStepBack(StepBack event, Emitter<AppointmentState> emit) {
    final current = _editable;
    if (current == null || current.step == 0) return;
    _slotRequest++;
    emit(current.copyWith(step: current.step - 1, slotsLoading: false));
  }
}
