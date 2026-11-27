import 'package:equatable/equatable.dart';

/// Enlem / boylam (derece).
class GeoPoint extends Equatable {
  const GeoPoint(this.latitude, this.longitude);
  final double latitude;
  final double longitude;
  @override List<Object?> get props => [latitude, longitude];
}

/// Müşterinin gördüğü berber salonu.
class SalonEntity extends Equatable {
  const SalonEntity({
    required this.id,
    required this.slug,
    required this.name,
    this.city,
    this.district,
    this.address,
    this.phone,
    this.location,
    this.distanceKm,
    this.nextFreeAt,
    this.freeSlotsToday,
    this.minPrice,
    this.bookingEnabled = true,
    this.fromDirectory = false,
    this.openingHours,
  });

  final String id;

  /// Adreste görünen kimlik (`/s/<slug>`).
  final String slug;
  final String name;
  final String? city;
  final String? district;
  final String? address;
  final String? phone;
  final GeoPoint? location;

  /// Müşterinin konumuna kuş uçuşu uzaklık; konum bilinmiyorsa boş.
  final double? distanceKm;

  /// Önümüzdeki birkaç gündeki ilk boş randevu (yerel saat). Sunucu
  /// hesaplar; boş saat yoksa veya bilinmiyorsa null.
  final DateTime? nextFreeAt;

  /// Bugün kalan boş saat sayısı; bilinmiyorsa null.
  final int? freeSlotsToday;

  /// En ucuz aktif hizmetin fiyatı; bilinmiyorsa null.
  final double? minPrice;

  /// Online randevu alınabilir mi. Rehber salonlarında kapalıdır: salon
  /// sayfası açılmaz, yalnızca arama ve yol tarifi sunulur.
  final bool bookingEnabled;

  /// Kayıt OpenStreetMap rehberinden mi (kaynak gösterilmeli, ODbL).
  final bool fromDirectory;

  /// OpenStreetMap biçiminde çalışma saati (ör. "Mo-Sa 09:00-20:00").
  final String? openingHours;

  /// "Kadıköy, İstanbul" biçiminde; ikisi de yoksa boş.
  String get area => [district, city]
      .whereType<String>()
      .where((part) => part.trim().isNotEmpty)
      .join(', ');

  /// "850 m" veya "2,4 km".
  String? get formattedDistance {
    final km = distanceKm;
    if (km == null) return null;
    // 10 m'ye yuvarlanır; 1000 m'ye yuvarlanan değer km olarak yazılır.
    final meters = (km * 100).round() * 10;
    if (meters < 1000) return '$meters m';
    final text = km.toStringAsFixed(km < 10 ? 1 : 0);
    return '${text.replaceAll('.', ',')} km';
  }

  @override
  List<Object?> get props => [
        id, slug, name, city, district, address, phone, location, distanceKm,
        nextFreeAt, freeSlotsToday, minPrice, bookingEnabled, fromDirectory,
        openingHours,
      ];
}
