import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/errors/failures.dart';
import '../../domain/entities/catalog_item_draft.dart';
import '../../domain/entities/catalog_item_entity.dart';
import '../../domain/repositories/i_catalog_admin_repository.dart';

// ── States ────────────────────────────────────────────────────────────────────
sealed class CatalogAdminState extends Equatable {
  const CatalogAdminState();
  @override List<Object?> get props => [];
}

final class CatalogAdminLoading extends CatalogAdminState {
  const CatalogAdminLoading();
}

/// Liste hiç yüklenemedi.
final class CatalogAdminError extends CatalogAdminState {
  const CatalogAdminError(this.message);
  final String message;
  @override List<Object?> get props => [message];
}

final class CatalogAdminLoaded extends CatalogAdminState {
  const CatalogAdminLoaded(this.items, {this.busy = false, this.message});

  /// Tüm kategoriler, gizliler dahil, müşteriye gösterilen sırayla.
  final List<CatalogItemEntity> items;

  /// Bir yazma işlemi sürüyor; yeni işlem başlatılmaz.
  final bool busy;

  /// Son işlemin hata veya uyarı mesajı (bir kez gösterilir).
  final String? message;

  List<CatalogItemEntity> inCategory(CatalogCategory category) =>
      items.where((i) => i.category == category).toList();

  @override List<Object?> get props => [items, busy, message];
}

// ── Cubit ─────────────────────────────────────────────────────────────────────

/// Yazma metotları başarılıysa `null`, değilse hata mesajı döndürür; form
/// hata durumunda açık kalır ve girilenler kaybolmaz.
///
/// Sıra numarası kategori içinde verilir.
class CatalogAdminCubit extends Cubit<CatalogAdminState> {
  CatalogAdminCubit(this._repository) : super(const CatalogAdminLoading());

  final ICatalogAdminRepository _repository;

  Future<void> load() async {
    emit(const CatalogAdminLoading());
    try {
      final items = await _repository.getAllItems();
      if (!isClosed) emit(CatalogAdminLoaded(items));
    } catch (e) {
      if (!isClosed) emit(CatalogAdminError(_messageOf(e)));
    }
  }

  Future<String?> create(CatalogItemDraft draft) {
    return _run((current) async {
      await _repository.createItem(
        draft,
        displayOrder: _nextOrder(current, draft.category),
      );
      return null;
    });
  }

  /// Kategori değişirse kayıt yeni kategorinin sonuna eklenir.
  Future<String?> update(CatalogItemEntity item, CatalogItemDraft draft) {
    return _run((current) async {
      await _repository.updateItem(
        item.id,
        draft,
        displayOrder: draft.category == item.category
            ? null
            : _nextOrder(current, draft.category),
      );
      return null;
    });
  }

  Future<String?> setVisible(String id, {required bool isVisible}) {
    return _run((_) async {
      await _repository.setVisible(id, isVisible: isVisible);
      return null;
    });
  }

  /// Dosya temizlenemese de kayıt silinmiştir: sonuç başarılıdır, uyarı
  /// [CatalogAdminLoaded.message] ile gösterilir.
  Future<String?> delete(String id) {
    return _run((_) async {
      final cleaned = await _repository.deleteItem(id);
      return cleaned ? null : AppStrings.imageCleanupFailed;
    });
  }

  /// Kaydı kendi kategorisinde bir yukarı (`-1`) veya aşağı (`1`) taşır.
  ///
  /// Kategorinin sıra numaraları 1'den başlayarak yeniden verilir; yalnızca
  /// numarası değişen satırlar yazılır. Yazmalar tek transaction değildir:
  /// biri başarısız olursa liste veritabanındaki haliyle yeniden okunur.
  Future<String?> move(String id, int offset) async {
    final current = state;
    if (current is! CatalogAdminLoaded) return null;
    final index = current.items.indexWhere((i) => i.id == id);
    if (index < 0) return null;
    final group = current.inCategory(current.items[index].category);
    final from = group.indexWhere((i) => i.id == id);
    final to = from + offset;
    if (to < 0 || to >= group.length) return null;

    return _run((_) async {
      group.insert(to, group.removeAt(from));
      for (var i = 0; i < group.length; i++) {
        if (group[i].displayOrder != i + 1) {
          await _repository.setDisplayOrder(group[i].id, i + 1);
        }
      }
      return null;
    });
  }

  int _nextOrder(CatalogAdminLoaded current, CatalogCategory category) {
    return 1 +
        current.inCategory(category).fold<int>(
              0,
              (max, i) => i.displayOrder > max ? i.displayOrder : max,
            );
  }

  /// [action] başarılıysa gösterilecek uyarıyı (yoksa `null`) döndürür.
  Future<String?> _run(
    Future<String?> Function(CatalogAdminLoaded current) action,
  ) async {
    final current = state;
    if (isClosed || current is! CatalogAdminLoaded) {
      return AppStrings.adminRequestFailed;
    }
    if (current.busy) return AppStrings.adminBusy;
    emit(CatalogAdminLoaded(current.items, busy: true));

    String? error;
    String? warning;
    try {
      warning = await action(current);
    } catch (e) {
      error = _messageOf(e);
    }

    // Başarısız işlemden sonra da oku: kısmen yazılmış olabilir.
    var items = current.items;
    String? reloadError;
    try {
      items = await _repository.getAllItems();
    } catch (_) {
      reloadError = AppStrings.adminReloadFailed;
    }

    if (!isClosed) {
      emit(CatalogAdminLoaded(
        items,
        message: error ?? warning ?? reloadError,
      ));
    }
    // Yazma başarılıysa yenileme hatası "kaydedilemedi" sayılmaz; aksi halde
    // tekrar denemek aynı kaydı ikinci kez ekler.
    return error;
  }

  String _messageOf(Object error) =>
      error is Failure ? error.message : AppStrings.adminRequestFailed;
}
