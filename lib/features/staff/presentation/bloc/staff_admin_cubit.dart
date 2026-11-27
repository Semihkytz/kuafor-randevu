import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/errors/failures.dart';
import '../../domain/entities/staff_draft.dart';
import '../../domain/entities/staff_entity.dart';
import '../../domain/repositories/i_staff_admin_repository.dart';

// ── States ────────────────────────────────────────────────────────────────────
sealed class StaffAdminState extends Equatable {
  const StaffAdminState();
  @override List<Object?> get props => [];
}

final class StaffAdminLoading extends StaffAdminState {
  const StaffAdminLoading();
}

/// Liste hiç yüklenemedi.
final class StaffAdminError extends StaffAdminState {
  const StaffAdminError(this.message);
  final String message;
  @override List<Object?> get props => [message];
}

final class StaffAdminLoaded extends StaffAdminState {
  const StaffAdminLoaded(this.staff, {this.busy = false, this.message});

  /// Pasifler dahil, kayıt sırasına göre.
  final List<StaffEntity> staff;

  /// Bir yazma işlemi sürüyor; yeni işlem başlatılmaz.
  final bool busy;

  /// Son işlemin hata mesajı (bir kez gösterilir).
  final String? message;

  @override List<Object?> get props => [staff, busy, message];
}

// ── Cubit ─────────────────────────────────────────────────────────────────────

/// Personel listesi. Yazma metotları başarılıysa `null`, değilse hata mesajı
/// döndürür.
class StaffAdminCubit extends Cubit<StaffAdminState> {
  StaffAdminCubit(this._repository) : super(const StaffAdminLoading());

  final IStaffAdminRepository _repository;

  Future<void> load() async {
    emit(const StaffAdminLoading());
    try {
      final staff = await _repository.getAllStaff();
      if (!isClosed) emit(StaffAdminLoaded(staff));
    } catch (e) {
      if (!isClosed) emit(StaffAdminError(_messageOf(e)));
    }
  }

  Future<String?> create(StaffDraft draft) =>
      _run(() => _repository.createStaff(draft));

  Future<String?> setActive(String id, {required bool isActive}) =>
      _run(() => _repository.setActive(id, isActive: isActive));

  /// Sayı alınamazsa `null`.
  Future<int?> upcomingAppointments(String id) async {
    try {
      return await _repository.countUpcomingAppointments(id);
    } catch (_) {
      return null;
    }
  }

  Future<String?> _run(Future<void> Function() action) async {
    final current = state;
    if (isClosed || current is! StaffAdminLoaded) {
      return AppStrings.adminRequestFailed;
    }
    if (current.busy) return AppStrings.adminBusy;
    emit(StaffAdminLoaded(current.staff, busy: true));

    String? error;
    try {
      await action();
    } catch (e) {
      error = _messageOf(e);
    }

    var staff = current.staff;
    String? reloadError;
    try {
      staff = await _repository.getAllStaff();
    } catch (_) {
      reloadError = AppStrings.adminReloadFailed;
    }

    if (!isClosed) {
      emit(StaffAdminLoaded(staff, message: error ?? reloadError));
    }
    // Yazma başarılıysa yenileme hatası "kaydedilemedi" sayılmaz; aksi halde
    // tekrar denemek aynı kişiyi ikinci kez ekler.
    return error;
  }

  String _messageOf(Object error) =>
      error is Failure ? error.message : AppStrings.adminRequestFailed;
}
