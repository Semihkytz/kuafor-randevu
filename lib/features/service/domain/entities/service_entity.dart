import 'package:equatable/equatable.dart';

enum ServiceRole { master, apprentice, both }

extension ServiceRoleX on ServiceRole {
  String get label {
    switch (this) {
      case ServiceRole.master: return 'Usta';
      case ServiceRole.apprentice: return 'Çırak';
      case ServiceRole.both: return 'Usta + Çırak';
    }
  }

  static ServiceRole fromString(String value) {
    switch (value) {
      case 'master': return ServiceRole.master;
      case 'apprentice': return ServiceRole.apprentice;
      case 'both': return ServiceRole.both;
      default: return ServiceRole.master;
    }
  }
}

class ServiceEntity extends Equatable {
  const ServiceEntity({
    required this.id,
    required this.name,
    this.description,
    required this.price,
    required this.durationMinutes,
    required this.assignedRole,
    this.apprenticeDurationMinutes,
    this.isActive = true,
    this.displayOrder = 0,
  });

  final String id;
  final String name;
  final String? description;
  final double price;
  final int durationMinutes;
  final ServiceRole assignedRole;

  /// For 'both' services: how many minutes the apprentice handles first.
  final int? apprenticeDurationMinutes;

  final bool isActive;
  final int displayOrder;

  /// Master duration = total - apprentice (for 'both' services)
  int get masterDurationMinutes {
    if (assignedRole == ServiceRole.both && apprenticeDurationMinutes != null) {
      return durationMinutes - apprenticeDurationMinutes!;
    }
    return durationMinutes;
  }

  String get formattedPrice => '${price.toStringAsFixed(0)} ₺';
  String get formattedDuration => '$durationMinutes dk';

  @override
  List<Object?> get props => [
    id, name, description, price, durationMinutes, assignedRole,
    apprenticeDurationMinutes, isActive, displayOrder,
  ];
}
