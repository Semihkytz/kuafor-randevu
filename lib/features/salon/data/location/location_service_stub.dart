import '../../../../core/constants/app_strings.dart';
import '../../domain/entities/salon_entity.dart';
import '../../domain/services/i_location_service.dart';

/// Tarayıcı ve telefon dışındaki platformlar: konum desteklenmiyor.
ILocationService createLocationService() => _UnsupportedLocationService();

class _UnsupportedLocationService implements ILocationService {
  @override
  Future<GeoPoint> currentLocation() async =>
      throw const LocationException(AppStrings.locationUnsupported);
}
