import '../../domain/entities/staff_entity.dart';

class StaffModel extends StaffEntity {
  const StaffModel({
    required super.id,
    required super.name,
    required super.role,
    super.phone,
    super.avatarUrl,
    required super.workingStart,
    required super.workingEnd,
    super.isActive,
  });

  factory StaffModel.fromJson(Map<String, dynamic> json) {
    return StaffModel(
      id: json['id'] as String,
      name: json['name'] as String,
      role: StaffRoleX.fromString(json['role'] as String),
      phone: json['phone'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      workingStart: json['working_start'] as String? ?? '09:00',
      workingEnd: json['working_end'] as String? ?? '20:00',
      isActive: json['is_active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'role': role == StaffRole.master ? 'master' : 'apprentice',
    'phone': phone,
    'avatar_url': avatarUrl,
    'working_start': workingStart,
    'working_end': workingEnd,
    'is_active': isActive,
  };
}
