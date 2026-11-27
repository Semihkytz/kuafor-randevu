import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/constants/app_strings.dart';
import '../../domain/entities/salon_entity.dart';
import '../../domain/repositories/i_salon_repository.dart';
import '../../domain/services/i_location_service.dart';
import '../../domain/services/salon_availability.dart';

class SalonDiscoveryState extends Equatable {
  const SalonDiscoveryState({
    this.salons = const [],
    this.search = '',
    this.location,
    this.sort = SalonSort.nearest,
    this.onlyToday = false,
    this.checkedAt,
    this.loading = true,
    this.locating = false,
    this.failed = false,
    this.locationMessage,
  });

  /// Sunucunun döndürdüğü sırayla (uzaklık, yoksa ad).
  final List<SalonEntity> salons;
  final String search;

  /// Müşterinin konumu; alındıysa sunucu en yakından uzağa sıralar.
  final GeoPoint? location;
  final SalonSort sort;

  /// Yalnızca bugün boş saati olanlar.
  final bool onlyToday;

  /// Boş saatlerin son kontrol zamanı; "bugün / yarın" bununla yazılır.
  final DateTime? checkedAt;
  final bool loading;
  final bool locating;

  /// Liste yüklenemedi.
  final bool failed;

  /// Konum alınamadıysa nedeni.
  final String? locationMessage;

  /// Ekranda gösterilen liste: süzülmüş ve sıralanmış.
  List<SalonEntity> get visibleSalons => SalonAvailability.arrange(
        salons,
        sort: sort,
        onlyToday: onlyToday,
        now: checkedAt ?? DateTime.now(),
      );

  /// [locationMessage] verilmezse silinir.
  SalonDiscoveryState copyWith({
    List<SalonEntity>? salons,
    String? search,
    GeoPoint? location,
    SalonSort? sort,
    bool? onlyToday,
    DateTime? checkedAt,
    bool? loading,
    bool? locating,
    bool? failed,
    String? locationMessage,
  }) {
    return SalonDiscoveryState(
      salons: salons ?? this.salons,
      search: search ?? this.search,
      location: location ?? this.location,
      sort: sort ?? this.sort,
      onlyToday: onlyToday ?? this.onlyToday,
      checkedAt: checkedAt ?? this.checkedAt,
      loading: loading ?? this.loading,
      locating: locating ?? this.locating,
      failed: failed ?? this.failed,
      locationMessage: locationMessage,
    );
  }

  @override
  List<Object?> get props => [
        salons, search, location, sort, onlyToday, checkedAt, loading,
        locating, failed, locationMessage,
      ];
}

class SalonDiscoveryCubit extends Cubit<SalonDiscoveryState> {
  /// [refreshEvery]: ekran açıkken boş saatler bu aralıkla sessizce
  /// yenilenir (randevular doldukça liste güncel kalsın). null: yenilemez.
  SalonDiscoveryCubit(
    this._salons,
    this._locationService, {
    DateTime Function()? clock,
    Duration? refreshEvery = const Duration(minutes: 1),
  })  : _clock = clock ?? DateTime.now,
        super(const SalonDiscoveryState()) {
    if (refreshEvery != null) {
      _timer = Timer.periodic(refreshEvery, (_) => refresh());
    }
  }

  final ISalonRepository _salons;
  final ILocationService _locationService;
  final DateTime Function() _clock;
  Timer? _timer;

  /// Geç gelen eski arama yanıtlarını ayırmak için.
  int _request = 0;

  Future<void> load() => _fetch(state);

  Future<void> search(String text) =>
      _fetch(state.copyWith(search: text.trim()));

  /// Listeyi yükleme göstergesi olmadan yeniler; hata olursa eski liste kalır.
  Future<void> refresh() async {
    if (state.loading || state.locating) return;
    await _fetch(state, silent: true);
  }

  void setSort(SalonSort sort) => emit(state.copyWith(sort: sort));

  void setOnlyToday(bool value) => emit(state.copyWith(onlyToday: value));

  /// Konum yalnızca müşteri istediğinde alınır. Liste en yakın önce.
  Future<void> findNearest() => _locate(SalonSort.nearest);

  /// "Hemen boş berber bul": konumla arar, ilk boş saati en erken olanı
  /// öne alır. Konum alınamazsa yine de en erken boş olanlar gösterilir.
  Future<void> findFreeNow() => _locate(SalonSort.soonest);

  Future<void> _locate(SalonSort sort) async {
    if (state.locating) return;
    emit(state.copyWith(locating: true, sort: sort));
    try {
      final location = await _locationService.currentLocation();
      if (isClosed) return;
      await _fetch(state.copyWith(location: location, locating: false));
    } catch (error) {
      if (isClosed) return;
      emit(state.copyWith(
        locating: false,
        locationMessage: error is LocationException
            ? error.message
            : AppStrings.locationFailed,
      ));
    }
  }

  Future<void> _fetch(SalonDiscoveryState base, {bool silent = false}) async {
    final request = ++_request;
    if (!silent) emit(base.copyWith(loading: true, failed: false));
    try {
      final salons = await _salons.findSalons(
        near: base.location,
        search: base.search,
      );
      if (isClosed || request != _request) return;
      emit(state.copyWith(
        salons: salons,
        checkedAt: _clock(),
        loading: false,
        failed: false,
      ));
    } catch (_) {
      if (isClosed || request != _request) return;
      if (silent) return;
      emit(state.copyWith(salons: const [], loading: false, failed: true));
    }
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
