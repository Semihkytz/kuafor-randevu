import '../../domain/entities/service_draft.dart';
import '../../domain/entities/service_entity.dart';

class ServiceModel extends ServiceEntity {
  const ServiceModel({
    required super.id,
    required super.name,
    super.description,
    required super.price,
    required super.durationMinutes,
    required super.assignedRole,
    super.apprenticeDurationMinutes,
    super.isActive,
    super.displayOrder,
  });

  factory ServiceModel.fromJson(Map<String, dynamic> json) {
    return ServiceModel(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      price: (json['price'] as num).toDouble(),
      durationMinutes: json['duration_minutes'] as int,
      assignedRole: ServiceRoleX.fromString(json['assigned_role'] as String),
      apprenticeDurationMinutes: json['apprentice_duration_minutes'] as int?,
      isActive: json['is_active'] as bool? ?? true,
      displayOrder: json['display_order'] as int? ?? 0,
    );
  }

  /// Panelden ekleme ve düzenlemede gönderilen sütunlar. `id` bilerek yok:
  /// veritabanı üretir.
  static Map<String, dynamic> draftToJson(ServiceDraft draft) => {
    'name': draft.name,
    'description': draft.description,
    'price': draft.price,
    'duration_minutes': draft.durationMinutes,
    'assigned_role': draft.assignedRole.name,
    'apprentice_duration_minutes': draft.apprenticeDurationMinutes,
  };

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'price': price,
    'duration_minutes': durationMinutes,
    'assigned_role': assignedRole.name,
    'apprentice_duration_minutes': apprenticeDurationMinutes,
    'is_active': isActive,
    'display_order': displayOrder,
  };
}
