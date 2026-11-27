import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:kuafor_app/core/constants/app_strings.dart';
import 'package:kuafor_app/features/salon/data/location/location_service_io.dart';
import 'package:kuafor_app/features/salon/domain/entities/salon_entity.dart';
import 'package:kuafor_app/features/salon/domain/services/i_location_service.dart';

class _Device implements LocationDevice {
  bool enabled = true;
  LocationPermission current = LocationPermission.whileInUse;
  LocationPermission afterRequest = LocationPermission.whileInUse;
  Object? positionError;
  int requests = 0;
  int reads = 0;

  @override
  Future<bool> serviceEnabled() async => enabled;

  @override
  Future<LocationPermission> checkPermission() async => current;

  @override
  Future<LocationPermission> requestPermission() async {
    requests++;
    return afterRequest;
  }

  @override
  Future<GeoPoint> position() async {
    reads++;
    final error = positionError;
    if (error != null) throw error;
    return const GeoPoint(40.99, 29.03);
  }
}

void main() {
  late _Device device;
  late DeviceLocationService service;

  setUp(() {
    device = _Device();
    service = DeviceLocationService(device);
  });

  Matcher fails(String message) => throwsA(
        isA<LocationException>().having((e) => e.message, 'message', message),
      );

  test('izin varsa sormadan konumu okur', () async {
    expect(await service.currentLocation(), const GeoPoint(40.99, 29.03));
    expect(device.requests, 0);
  });

  test('izin yoksa bir kez sorar; verilirse okur', () async {
    device.current = LocationPermission.denied;

    expect(await service.currentLocation(), const GeoPoint(40.99, 29.03));
    expect(device.requests, 1);
  });

  test('izin reddedilirse il / ilçe aramasını önerir', () async {
    device.current = LocationPermission.denied;
    device.afterRequest = LocationPermission.denied;

    await expectLater(
        service.currentLocation(), fails(AppStrings.locationDenied));
    expect(device.reads, 0);
  });

  test('kalıcı retle ayarlara yönlendirir, tekrar sormaz', () async {
    device.current = LocationPermission.deniedForever;

    await expectLater(
        service.currentLocation(), fails(AppStrings.locationDeniedForever));
    expect(device.requests, 0);
  });

  test('konum servisi kapalıysa izin sormaz', () async {
    device.enabled = false;

    await expectLater(
        service.currentLocation(), fails(AppStrings.locationServiceOff));
    expect(device.requests, 0);
  });

  test('konum okunamazsa (zaman aşımı vb.) anlaşılır hata verir', () async {
    device.positionError = Exception('timeout');

    await expectLater(
        service.currentLocation(), fails(AppStrings.locationFailed));
  });
}
