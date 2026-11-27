import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/errors/failures.dart';
import '../../domain/entities/owner_salon.dart';
import '../../domain/entities/salon_entity.dart';
import '../../domain/repositories/i_owner_salon_repository.dart';
import '../../domain/services/i_location_service.dart';

class OwnerSalonState extends Equatable {
  const OwnerSalonState({
    this.loading = true,
    this.failed = false,
    this.salon,
    this.saving = false,
    this.locating = false,
    this.location,
    this.registeredSlug,
    this.message,
    this.messageId = 0,
  });

  final bool loading;
  final bool failed;

  /// Kullanıcının salonu; yoksa null (kurulum formu gösterilir).
  final OwnerSalon? salon;
  final bool saving;
  final bool locating;

  /// Formda seçilen konum (salonun kayıtlı konumunun yerine geçer).
  final GeoPoint? location;

  /// Kurulum bitti; panel açılabilir.
  final String? registeredSlug;

  /// Kullanıcıya gösterilecek son mesaj; [messageId] her yenisinde artar.
  final String? message;
  final int messageId;

  /// Formda gösterilecek konum.
  GeoPoint? get effectiveLocation => location ?? salon?.salon.location;

  OwnerSalonState copyWith({
    bool? loading,
    bool? failed,
    OwnerSalon? salon,
    bool? saving,
    bool? locating,
    GeoPoint? location,
    String? registeredSlug,
    String? message,
  }) {
    return OwnerSalonState(
      loading: loading ?? this.loading,
      failed: failed ?? this.failed,
      salon: salon ?? this.salon,
      saving: saving ?? this.saving,
      locating: locating ?? this.locating,
      location: location ?? this.location,
      registeredSlug: registeredSlug ?? this.registeredSlug,
      message: message ?? this.message,
      messageId: message != null ? messageId + 1 : messageId,
    );
  }

  @override
  List<Object?> get props => [
        loading, failed, salon, saving, locating, location, registeredSlug,
        message, messageId,
      ];
}

/// "Salonunu kur" ve panelin "Salon" bölümü.
class OwnerSalonCubit extends Cubit<OwnerSalonState> {
  OwnerSalonCubit(this._repository, this._locationService)
      : super(const OwnerSalonState());

  final IOwnerSalonRepository _repository;
  final ILocationService _locationService;

  Future<void> load() async {
    emit(const OwnerSalonState());
    try {
      final salon = await _repository.getMySalon();
      if (isClosed) return;
      emit(OwnerSalonState(loading: false, salon: salon));
    } catch (_) {
      if (!isClosed) emit(const OwnerSalonState(loading: false, failed: true));
    }
  }

  /// Berber salondayken konumunu salon konumu olarak alır.
  Future<void> locate() async {
    if (state.locating) return;
    emit(state.copyWith(locating: true));
    try {
      final point = await _locationService.currentLocation();
      if (!isClosed) {
        emit(state.copyWith(
          locating: false,
          location: point,
          message: AppStrings.locationSaved,
        ));
      }
    } catch (error) {
      if (isClosed) return;
      emit(state.copyWith(
        locating: false,
        message: error is LocationException
            ? error.message
            : AppStrings.locationFailed,
      ));
    }
  }

  Future<void> register(SalonDraft draft) => _run(() async {
        final slug = await _repository.register(_withLocation(draft));
        final salon = await _repository.getMySalon();
        emit(state.copyWith(
          saving: false,
          salon: salon,
          registeredSlug: slug,
          message: AppStrings.salonCreated,
        ));
      });

  Future<void> save(SalonDraft draft) => _run(() async {
        final current = state.salon!;
        await _repository.update(current.salon.id, _withLocation(draft));
        final salon = await _repository.getMySalon();
        emit(state.copyWith(
          saving: false,
          salon: salon,
          message: AppStrings.salonSaved,
        ));
      });

  Future<void> requestPublish() => _run(() async {
        final status = await _repository.requestPublish();
        final salon = await _repository.getMySalon();
        emit(state.copyWith(
          saving: false,
          salon: salon,
          message: status == SalonPublishStatus.published
              ? AppStrings.salonAlreadyPublished
              : AppStrings.publishRequested,
        ));
      });

  SalonDraft _withLocation(SalonDraft draft) => SalonDraft(
        name: draft.name,
        ownerName: draft.ownerName,
        city: draft.city,
        district: draft.district,
        address: draft.address,
        phone: draft.phone,
        location: state.effectiveLocation,
        workingStart: draft.workingStart,
        workingEnd: draft.workingEnd,
      );

  Future<void> _run(Future<void> Function() action) async {
    if (state.saving) return;
    emit(state.copyWith(saving: true));
    try {
      await action();
    } catch (error) {
      if (isClosed) return;
      emit(state.copyWith(
        saving: false,
        message: error is Failure ? error.message : AppStrings.adminSaveFailed,
      ));
    }
  }
}
