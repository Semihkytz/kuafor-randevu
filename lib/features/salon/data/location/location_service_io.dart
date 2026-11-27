import 'dart:io' show Platform;

import 'package:geolocator/geolocator.dart';
import '../../../../core/constants/app_strings.dart';
import '../../domain/entities/salon_entity.dart';
import '../../domain/services/i_location_service.dart';
import 'location_service_stub.dart' as stub;

/// Telefon (Android / iOS): cihazın konum servisi (`geolocator`).
/// Masaüstü ve testler: "desteklenmiyor".
ILocationService createLocationService() =>
    Platform.isAndroid || Platform.isIOS
        ? DeviceLocationService(GeolocatorDevice())
        : stub.createLocationService();

/// Cihaz konumuna erişim; test için ayrı tutuldu.
abstract interface class LocationDevice {
  Future<bool> serviceEnabled();
  Future<LocationPermission> checkPermission();
  Future<LocationPermission> requestPermission();
  Future<GeoPoint> position();
}

class GeolocatorDevice implements LocationDevice {
  @override
  Future<bool> serviceEnabled() => Geolocator.isLocationServiceEnabled();

  @override
  Future<LocationPermission> checkPermission() => Geolocator.checkPermission();

  @override
  Future<LocationPermission> requestPermission() =>
      Geolocator.requestPermission();

  @override
  Future<GeoPoint> position() async {
    // Berber bulmak için ~100 m yeter; hızlı ve pil dostu.
    final p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.medium,
        timeLimit: Duration(seconds: 15),
      ),
    );
    return GeoPoint(p.latitude, p.longitude);
  }
}

/// İzni yalnızca müşteri konum istediğinde sorar. Her hata, kullanıcıya
/// gösterilecek bir [LocationException]'a çevrilir.
class DeviceLocationService implements ILocationService {
  DeviceLocationService(this._device);
  final LocationDevice _device;

  @override
  Future<GeoPoint> currentLocation() async {
    if (!await _device.serviceEnabled()) {
      throw const LocationException(AppStrings.locationServiceOff);
    }

    var permission = await _device.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await _device.requestPermission();
    }
    switch (permission) {
      case LocationPermission.denied:
        throw const LocationException(AppStrings.locationDenied);
      case LocationPermission.deniedForever:
        throw const LocationException(AppStrings.locationDeniedForever);
      case LocationPermission.unableToDetermine:
        throw const LocationException(AppStrings.locationFailed);
      case LocationPermission.whileInUse:
      case LocationPermission.always:
        break;
    }

    try {
      return await _device.position();
    } catch (_) {
      throw const LocationException(AppStrings.locationFailed);
    }
  }
}
