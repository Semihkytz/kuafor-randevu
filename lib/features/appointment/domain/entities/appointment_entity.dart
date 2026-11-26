import 'package:equatable/equatable.dart';

enum AppointmentStatus { pending, confirmed, completed, cancelled }

extension AppointmentStatusX on AppointmentStatus {
  String get label {
    switch (this) {
      case AppointmentStatus.pending: return 'Bekliyor';
      case AppointmentStatus.confirmed: return 'Onaylandı';
      case AppointmentStatus.completed: return 'Tamamlandı';
      case AppointmentStatus.cancelled: return 'İptal';
    }
  }

  static AppointmentStatus fromString(String value) {
    switch (value) {
      case 'confirmed': return AppointmentStatus.confirmed;
      case 'completed': return AppointmentStatus.completed;
      case 'cancelled': return AppointmentStatus.cancelled;
      default: return AppointmentStatus.pending;
    }
  }
}

class AppointmentSegmentEntity extends Equatable {
  const AppointmentSegmentEntity({
    required this.id,
    required this.appointmentId,
    required this.staffId,
    required this.staffName,
    required this.staffRole,
    required this.startsAt,
    required this.endsAt,
  });

  final String id;
  final String appointmentId;
  final String staffId;
  final String staffName;
  final String staffRole; // 'master' | 'apprentice'
  final DateTime startsAt;
  final DateTime endsAt;

  @override
  List<Object?> get props => [id, appointmentId, staffId, startsAt, endsAt];
}

class AppointmentEntity extends Equatable {
  const AppointmentEntity({
    required this.id,
    required this.serviceId,
    required this.serviceName,
    required this.customerName,
    this.customerPhone,
    this.notes,
    required this.status,
    required this.totalPrice,
    required this.segments,
    required this.createdAt,
  });

  final String id;
  final String serviceId;
  final String serviceName;
  final String customerName;
  final String? customerPhone;
  final String? notes;
  final AppointmentStatus status;
  final double totalPrice;
  final List<AppointmentSegmentEntity> segments;
  final DateTime createdAt;

  /// The earliest start time across all segments
  DateTime get startsAt {
    if (segments.isEmpty) return createdAt;
    return segments.map((s) => s.startsAt).reduce(
      (a, b) => a.isBefore(b) ? a : b,
    );
  }

  /// The latest end time across all segments
  DateTime get endsAt {
    if (segments.isEmpty) return createdAt;
    return segments.map((s) => s.endsAt).reduce(
      (a, b) => a.isAfter(b) ? a : b,
    );
  }

  @override
  List<Object?> get props => [id, serviceId, customerName, status, createdAt];
}
