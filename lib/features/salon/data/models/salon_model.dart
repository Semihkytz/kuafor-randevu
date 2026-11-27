import '../../domain/entities/salon_entity.dart';

class SalonModel extends SalonEntity {
  const SalonModel({
    required super.id,
    required super.slug,
    required super.name,
    super.city,
    super.district,
    super.address,
    super.phone,
    super.location,
    super.distanceKm,
    super.nextFreeAt,
    super.freeSlotsToday,
    super.minPrice,
    super.bookingEnabled,
    super.fromDirectory,
    super.openingHours,
  });

  factory SalonModel.fromJson(Map<String, dynamic> json) {
    final latitude = json['latitude'] as num?;
    final longitude = json['longitude'] as num?;
    final nextFree = json['next_free_at'] as String?;
    return SalonModel(
      id: json['id'] as String,
      slug: json['slug'] as String,
      name: json['name'] as String,
      city: json['city'] as String?,
      district: json['district'] as String?,
      address: json['address'] as String?,
      phone: json['phone'] as String?,
      location: latitude == null || longitude == null
          ? null
          : GeoPoint(latitude.toDouble(), longitude.toDouble()),
      distanceKm: (json['distance_km'] as num?)?.toDouble(),
      // Sunucu UTC döner; ekranda yerel saat.
      nextFreeAt: nextFree == null ? null : DateTime.parse(nextFree).toLocal(),
      freeSlotsToday: (json['free_slots_today'] as num?)?.toInt(),
      minPrice: _number(json['min_price']),
      // get_salon bu alanları döndürmez: oradan gelen salon randevuya açıktır.
      bookingEnabled: json['booking_enabled'] as bool? ?? true,
      fromDirectory: json['source'] == 'osm',
      openingHours: json['opening_hours'] as String?,
    );
  }

  /// NUMERIC sütunu PostgREST'ten sayı veya metin olarak gelebilir.
  static double? _number(Object? value) => switch (value) {
        num n => n.toDouble(),
        String s => double.tryParse(s),
        _ => null,
      };
}
