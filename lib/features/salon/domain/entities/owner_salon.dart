import 'package:equatable/equatable.dart';
import 'salon_entity.dart';

/// Berberin girdiği salon bilgileri (kurulum ve düzenleme formu).
class SalonDraft extends Equatable {
  const SalonDraft({
    required this.name,
    this.ownerName = '',
    this.city = '',
    this.district = '',
    this.address = '',
    this.phone = '',
    this.location,
    this.workingStart = '09:00',
    this.workingEnd = '20:00',
  });

  final String name;

  /// Yalnızca kurulumda: salonu kuran kişi ustası ve yöneticisi olur.
  final String ownerName;
  final String city;
  final String district;
  final String address;
  final String phone;
  final GeoPoint? location;

  /// Yalnızca kurulumda, 'HH:mm'. Sonra Personel bölümünden değişir.
  final String workingStart;
  final String workingEnd;

  @override
  List<Object?> get props => [
        name, ownerName, city, district, address, phone, location,
        workingStart, workingEnd,
      ];
}

enum SalonPublishStatus {
  /// Henüz başvuru yok; müşteri göremez.
  draft,

  /// Başvuru alındı, platform onayı bekleniyor.
  pending,

  /// Listede görünür, randevu alınır.
  published,
}

/// Giriş yapan berberin kendi salonu.
class OwnerSalon extends Equatable {
  const OwnerSalon({required this.salon, required this.status});

  final SalonEntity salon;
  final SalonPublishStatus status;

  SalonDraft toDraft() => SalonDraft(
        name: salon.name,
        city: salon.city ?? '',
        district: salon.district ?? '',
        address: salon.address ?? '',
        phone: salon.phone ?? '',
        location: salon.location,
      );

  @override
  List<Object?> get props => [salon, status];
}
