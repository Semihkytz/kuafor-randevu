import 'dart:async';
import 'dart:js_interop';

import '../../../../core/constants/app_strings.dart';
import '../../domain/entities/salon_entity.dart';
import '../../domain/services/i_location_service.dart';

/// Tarayıcının konum servisi (`navigator.geolocation`). Yalnızca HTTPS veya
/// `localhost` üzerinde çalışır; tarayıcı kullanıcıdan izin ister.
ILocationService createLocationService() => _BrowserLocationService();

@JS('navigator.geolocation')
external _Geolocation? get _geolocation;

extension type _Geolocation._(JSObject _) implements JSObject {
  external void getCurrentPosition(
    JSFunction onSuccess,
    JSFunction onError,
    _Options options,
  );
}

extension type _Options._(JSObject _) implements JSObject {
  external factory _Options({int timeout, int maximumAge});
}

extension type _Position._(JSObject _) implements JSObject {
  external _Coordinates get coords;
}

extension type _Coordinates._(JSObject _) implements JSObject {
  external double get latitude;
  external double get longitude;
}

extension type _PositionError._(JSObject _) implements JSObject {
  /// 1: izin verilmedi, 2: konum bulunamadı, 3: zaman aşımı.
  external int get code;
}

class _BrowserLocationService implements ILocationService {
  @override
  Future<GeoPoint> currentLocation() {
    final geolocation = _geolocation;
    if (geolocation == null) {
      return Future.error(
        const LocationException(AppStrings.locationUnsupported),
      );
    }

    final result = Completer<GeoPoint>();

    void onSuccess(_Position position) {
      if (result.isCompleted) return;
      result.complete(GeoPoint(
        position.coords.latitude,
        position.coords.longitude,
      ));
    }

    void onError(_PositionError error) {
      if (result.isCompleted) return;
      result.completeError(LocationException(
        error.code == 1
            ? AppStrings.locationDenied
            : AppStrings.locationFailed,
      ));
    }

    geolocation.getCurrentPosition(
      onSuccess.toJS,
      onError.toJS,
      _Options(timeout: 10000, maximumAge: 60000),
    );

    // İzin penceresi yanıtsız kalırsa tarayıcının süresi işlemez.
    return result.future.timeout(
      const Duration(seconds: 30),
      onTimeout: () =>
          throw const LocationException(AppStrings.locationFailed),
    );
  }
}
