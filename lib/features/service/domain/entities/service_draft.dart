import 'package:equatable/equatable.dart';

import 'service_entity.dart';

/// Panelde formdan girilen hizmet alanları.
///
/// `id`, sıra ve aktiflik burada yok: formu kaydetmek, o sırada değişmiş olan
/// sırayı veya aktifliği eski haline döndürmemeli.
class ServiceDraft extends Equatable {
  const ServiceDraft({
    required this.name,
    this.description,
    required this.price,
    required this.durationMinutes,
    required this.assignedRole,
    this.apprenticeDurationMinutes,
  });

  final String name;
  final String? description;
  final double price;
  final int durationMinutes;
  final ServiceRole assignedRole;

  /// Yalnızca [ServiceRole.both] için dolu; diğer rollerde veritabanı
  /// `NULL` ister.
  final int? apprenticeDurationMinutes;

  @override
  List<Object?> get props => [
    name, description, price, durationMinutes, assignedRole,
    apprenticeDurationMinutes,
  ];
}
