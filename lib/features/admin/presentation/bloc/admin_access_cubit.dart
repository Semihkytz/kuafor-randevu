import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/repositories/i_admin_access_repository.dart';

sealed class AdminAccessState extends Equatable {
  const AdminAccessState();
  @override List<Object?> get props => [];
}

final class AdminAccessChecking extends AdminAccessState {
  const AdminAccessChecking();
}

final class AdminAccessGranted extends AdminAccessState {
  const AdminAccessGranted();
}

final class AdminAccessDenied extends AdminAccessState {
  const AdminAccessDenied();
}

/// Yetki sorgulanamadı (bağlantı yok veya `005_admin.sql` çalıştırılmamış).
final class AdminAccessError extends AdminAccessState {
  const AdminAccessError();
}

/// Yalnızca ekranın ne göstereceğini belirler; veriyi RLS korur.
class AdminAccessCubit extends Cubit<AdminAccessState> {
  AdminAccessCubit(this._repository) : super(const AdminAccessChecking());

  final IAdminAccessRepository _repository;

  Future<void> check() async {
    emit(const AdminAccessChecking());
    try {
      final isAdmin = await _repository.isAdmin();
      if (isClosed) return;
      emit(isAdmin ? const AdminAccessGranted() : const AdminAccessDenied());
    } catch (_) {
      if (!isClosed) emit(const AdminAccessError());
    }
  }
}
