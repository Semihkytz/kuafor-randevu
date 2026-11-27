import 'package:equatable/equatable.dart';

import 'staff_entity.dart';

/// Panelde girilen personel bilgileri. Kimlik veritabanında üretilir;
/// aktiflik ayrı yazılır, giriş hesabı ve yönetici yetkisi panelden verilmez.
class StaffDraft extends Equatable {
  const StaffDraft({
    required this.name,
    required this.role,
    this.phone,
    required this.workingStart,
    required this.workingEnd,
  });

  final String name;
  final StaffRole role;
  final String? phone;
  final String workingStart; // 'HH:mm'
  final String workingEnd; // 'HH:mm'

  @override
  List<Object?> get props => [name, role, phone, workingStart, workingEnd];
}
