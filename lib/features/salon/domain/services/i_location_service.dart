import '../entities/salon_entity.dart';

/// Cihazın konumu alınamadı; [message] kullanıcıya gösterilir.
class LocationException implements Exception {
  const LocationException(this.message);
  final String message;

  @override
  String toString() => 'LocationException: $message';
}

abstract interface class ILocationService {
  /// Cihazın şu anki konumu. Alınamazsa [LocationException].
  Future<GeoPoint> currentLocation();
}
