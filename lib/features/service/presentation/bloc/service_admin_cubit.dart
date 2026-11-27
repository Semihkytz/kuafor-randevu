import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/errors/failures.dart';
import '../../domain/entities/service_draft.dart';
import '../../domain/entities/service_entity.dart';
import '../../domain/repositories/i_service_admin_repository.dart';

// ── States ────────────────────────────────────────────────────────────────────
sealed class ServiceAdminState extends Equatable {
  const ServiceAdminState();
  @override List<Object?> get props => [];
}

final class ServiceAdminLoading extends ServiceAdminState {
  const ServiceAdminLoading();
}

/// Liste hiç yüklenemedi.
final class ServiceAdminError extends ServiceAdminState {
  const ServiceAdminError(this.message);
  final String message;
  @override List<Object?> get props => [message];
}

final class ServiceAdminLoaded extends ServiceAdminState {
  const ServiceAdminLoaded(this.services, {this.busy = false, this.message});

  /// Pasifler dahil, müşteriye gösterilen sırayla.
  final List<ServiceEntity> services;

  /// Bir yazma işlemi sürüyor; yeni işlem başlatılmaz.
  final bool busy;

  /// Son işlemin hata mesajı (bir kez gösterilir).
  final String? message;

  @override List<Object?> get props => [services, busy, message];
}

// ── Cubit ─────────────────────────────────────────────────────────────────────

/// Yazma metotları başarılıysa `null`, değilse hata mesajı döndürür; form
/// hata durumunda açık kalır ve girilenler kaybolmaz.
class ServiceAdminCubit extends Cubit<ServiceAdminState> {
  ServiceAdminCubit(this._repository) : super(const ServiceAdminLoading());

  final IServiceAdminRepository _repository;

  Future<void> load() async {
    emit(const ServiceAdminLoading());
    try {
      final services = await _repository.getAllServices();
      if (!isClosed) emit(ServiceAdminLoaded(services));
    } catch (e) {
      if (!isClosed) emit(ServiceAdminError(_messageOf(e)));
    }
  }

  Future<String?> create(ServiceDraft draft) {
    return _run((services) {
      final last = services.fold<int>(
        0,
        (max, s) => s.displayOrder > max ? s.displayOrder : max,
      );
      return _repository.createService(draft, displayOrder: last + 1);
    });
  }

  Future<String?> update(String id, ServiceDraft draft) =>
      _run((_) => _repository.updateService(id, draft));

  Future<String?> setActive(String id, {required bool isActive}) =>
      _run((_) => _repository.setActive(id, isActive: isActive));

  /// Hizmeti listede bir yukarı (`-1`) veya aşağı (`1`) taşır.
  ///
  /// Sıra numaraları 1'den başlayarak yeniden verilir; yalnızca numarası
  /// değişen satırlar yazılır. Yazmalar tek transaction değildir: biri
  /// başarısız olursa liste veritabanındaki haliyle yeniden okunur.
  Future<String?> move(String id, int offset) async {
    final current = state;
    if (current is! ServiceAdminLoaded) return null;
    final from = current.services.indexWhere((s) => s.id == id);
    final to = from + offset;
    if (from < 0 || to < 0 || to >= current.services.length) return null;

    return _run((services) async {
      final reordered = [...services];
      reordered.insert(to, reordered.removeAt(from));
      for (var i = 0; i < reordered.length; i++) {
        if (reordered[i].displayOrder != i + 1) {
          await _repository.setDisplayOrder(reordered[i].id, i + 1);
        }
      }
    });
  }

  Future<String?> _run(
    Future<void> Function(List<ServiceEntity> services) action,
  ) async {
    final current = state;
    if (isClosed || current is! ServiceAdminLoaded) {
      return AppStrings.adminRequestFailed;
    }
    if (current.busy) return AppStrings.adminBusy;
    emit(ServiceAdminLoaded(current.services, busy: true));

    String? error;
    try {
      await action(current.services);
    } catch (e) {
      error = _messageOf(e);
    }

    // Başarısız işlemden sonra da oku: kısmen yazılmış olabilir.
    var services = current.services;
    String? reloadError;
    try {
      services = await _repository.getAllServices();
    } catch (_) {
      reloadError = AppStrings.adminReloadFailed;
    }

    if (!isClosed) {
      emit(ServiceAdminLoaded(services, message: error ?? reloadError));
    }
    // Yazma başarılıysa yenileme hatası "kaydedilemedi" sayılmaz; aksi halde
    // tekrar denemek aynı hizmeti ikinci kez ekler.
    return error;
  }

  String _messageOf(Object error) =>
      error is Failure ? error.message : AppStrings.adminRequestFailed;
}
