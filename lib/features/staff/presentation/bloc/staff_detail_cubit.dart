import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/errors/failures.dart';
import '../../domain/entities/break_draft.dart';
import '../../domain/entities/break_entity.dart';
import '../../domain/entities/staff_draft.dart';
import '../../domain/entities/staff_entity.dart';
import '../../domain/repositories/i_break_admin_repository.dart';
import '../../domain/repositories/i_staff_admin_repository.dart';
import '../../domain/services/booking_staff.dart';

// ── States ────────────────────────────────────────────────────────────────────
sealed class StaffDetailState extends Equatable {
  const StaffDetailState();
  @override List<Object?> get props => [];
}

final class StaffDetailLoading extends StaffDetailState {
  const StaffDetailLoading();
}

/// Personel yüklenemedi veya bulunamadı.
final class StaffDetailError extends StaffDetailState {
  const StaffDetailError(this.message);
  final String message;
  @override List<Object?> get props => [message];
}

final class StaffDetailLoaded extends StaffDetailState {
  const StaffDetailLoaded({
    required this.staff,
    required this.takesBookings,
    required this.breaks,
    this.busy = false,
    this.message,
  });

  final StaffEntity staff;

  /// Randevu akışı bu kişiyi kullanıyor mu (bkz. [BookingStaff]).
  final bool takesBookings;

  /// [BreakEntity.compare] sırasıyla.
  final List<BreakEntity> breaks;

  final bool busy;
  final String? message;

  StaffDetailLoaded _with({bool busy = false, String? message}) =>
      StaffDetailLoaded(
        staff: staff,
        takesBookings: takesBookings,
        breaks: breaks,
        busy: busy,
        message: message,
      );

  @override
  List<Object?> get props => [staff, takesBookings, breaks, busy, message];
}

// ── Cubit ─────────────────────────────────────────────────────────────────────

/// Tek personelin bilgileri, mesaisi ve molaları. Yazma metotları başarılıysa
/// `null`, değilse hata mesajı döndürür.
class StaffDetailCubit extends Cubit<StaffDetailState> {
  StaffDetailCubit(this._staffRepository, this._breakRepository, this.staffId)
      : super(const StaffDetailLoading());

  final IStaffAdminRepository _staffRepository;
  final IBreakAdminRepository _breakRepository;
  final String staffId;

  Future<void> load() async {
    emit(const StaffDetailLoading());
    try {
      final loaded = await _fetch();
      if (!isClosed) {
        emit(loaded ?? const StaffDetailError(AppStrings.staffNotFound));
      }
    } catch (e) {
      if (!isClosed) emit(StaffDetailError(_messageOf(e)));
    }
  }

  Future<String?> updateStaff(StaffDraft draft) =>
      _run(() => _staffRepository.updateStaff(staffId, draft));

  Future<String?> createBreak(BreakDraft draft) =>
      _run(() => _breakRepository.createBreak(staffId, draft));

  Future<String?> updateBreak(String id, BreakDraft draft) =>
      _run(() => _breakRepository.updateBreak(id, draft));

  Future<String?> deleteBreak(String id) =>
      _run(() => _breakRepository.deleteBreak(id));

  /// Personel artık yoksa `null`.
  Future<StaffDetailLoaded?> _fetch() async {
    final staffRequest = _staffRepository.getAllStaff();
    final breaksRequest = _breakRepository.getBreaks(staffId);
    // Biri hata verirse diğeri sahipsiz hata bırakmasın.
    await Future.wait<Object>([staffRequest, breaksRequest]);
    final all = await staffRequest;
    final breaks = [...await breaksRequest]..sort(BreakEntity.compare);

    final staff = all.where((s) => s.id == staffId).firstOrNull;
    if (staff == null) return null;
    return StaffDetailLoaded(
      staff: staff,
      takesBookings: BookingStaff.from(all).includes(staffId),
      breaks: breaks,
    );
  }

  Future<String?> _run(Future<void> Function() action) async {
    final current = state;
    if (isClosed || current is! StaffDetailLoaded) {
      return AppStrings.adminRequestFailed;
    }
    if (current.busy) return AppStrings.adminBusy;
    emit(current._with(busy: true));

    String? error;
    try {
      await action();
    } catch (e) {
      error = _messageOf(e);
    }

    var next = current;
    String? reloadError;
    try {
      next = await _fetch() ?? current;
    } catch (_) {
      reloadError = AppStrings.adminReloadFailed;
    }

    if (!isClosed) emit(next._with(message: error ?? reloadError));
    return error;
  }

  String _messageOf(Object error) =>
      error is Failure ? error.message : AppStrings.adminRequestFailed;
}
