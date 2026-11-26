import '../../domain/entities/appointment_entity.dart';

class AppointmentSegmentModel extends AppointmentSegmentEntity {
  const AppointmentSegmentModel({
    required super.id,
    required super.appointmentId,
    required super.staffId,
    required super.staffName,
    required super.staffRole,
    required super.startsAt,
    required super.endsAt,
  });

  factory AppointmentSegmentModel.fromJson(Map<String, dynamic> json) {
    final staffJson = json['staff'] as Map<String, dynamic>?;
    return AppointmentSegmentModel(
      id: json['id'] as String,
      appointmentId: json['appointment_id'] as String,
      staffId: json['staff_id'] as String,
      staffName: staffJson?['name'] as String? ?? 'Personel',
      staffRole: staffJson?['role'] as String? ?? 'master',
      startsAt: DateTime.parse(json['starts_at'] as String).toLocal(),
      endsAt: DateTime.parse(json['ends_at'] as String).toLocal(),
    );
  }

  Map<String, dynamic> toInsertJson() => {
    'appointment_id': appointmentId,
    'staff_id': staffId,
    'starts_at': startsAt.toIso8601String(),
    'ends_at': endsAt.toIso8601String(),
  };
}

class AppointmentModel extends AppointmentEntity {
  const AppointmentModel({
    required super.id,
    required super.serviceId,
    required super.serviceName,
    required super.customerName,
    super.customerPhone,
    super.notes,
    required super.status,
    required super.totalPrice,
    required super.segments,
    required super.createdAt,
  });

  factory AppointmentModel.fromJson(Map<String, dynamic> json) {
    final serviceJson = json['services'] as Map<String, dynamic>?;
    final segmentsJson =
        json['appointment_segments'] as List<dynamic>? ?? [];

    return AppointmentModel(
      id: json['id'] as String,
      serviceId: json['service_id'] as String,
      serviceName: serviceJson?['name'] as String? ?? '',
      customerName: json['customer_name'] as String,
      customerPhone: json['customer_phone'] as String?,
      notes: json['notes'] as String?,
      status: AppointmentStatusX.fromString(json['status'] as String),
      totalPrice: (json['total_price'] as num).toDouble(),
      segments: segmentsJson
          .map((s) => AppointmentSegmentModel.fromJson(
                s as Map<String, dynamic>,
              ))
          .toList(),
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
    );
  }
}
