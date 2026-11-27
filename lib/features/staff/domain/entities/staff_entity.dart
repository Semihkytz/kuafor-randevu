import 'package:equatable/equatable.dart';

enum StaffRole { master, apprentice }

extension StaffRoleX on StaffRole {
  String get label {
    switch (this) {
      case StaffRole.master: return 'Usta';
      case StaffRole.apprentice: return 'Çırak';
    }
  }

  static StaffRole fromString(String value) {
    return value == 'master' ? StaffRole.master : StaffRole.apprentice;
  }
}

class StaffEntity extends Equatable {
  const StaffEntity({
    required this.id,
    required this.name,
    required this.role,
    this.phone,
    this.avatarUrl,
    required this.workingStart,
    required this.workingEnd,
    this.isActive = true,
  });

  final String id;
  final String name;
  final StaffRole role;
  final String? phone;
  final String? avatarUrl;
  final String workingStart; // 'HH:mm'
  final String workingEnd;   // 'HH:mm'
  final bool isActive;

  @override
  List<Object?> get props => [
    id, name, role, phone, avatarUrl, workingStart, workingEnd, isActive,
  ];
}
