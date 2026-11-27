import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/constants/app_strings.dart';
import '../../domain/entities/catalog_item_entity.dart';
import '../../domain/usecases/get_catalog_items.dart';

// State
sealed class CatalogState extends Equatable {
  const CatalogState();
  @override List<Object?> get props => [];
}

final class CatalogInitial extends CatalogState {
  const CatalogInitial();
}

final class CatalogLoading extends CatalogState {
  const CatalogLoading();
}

final class CatalogLoaded extends CatalogState {
  const CatalogLoaded({
    required this.items,
    required this.selectedCategory,
  });
  final List<CatalogItemEntity> items;
  final CatalogCategory? selectedCategory;

  List<CatalogItemEntity> get filteredItems {
    if (selectedCategory == null) return items;
    return items.where((i) => i.category == selectedCategory).toList();
  }

  CatalogLoaded copyWith({
    List<CatalogItemEntity>? items,
    CatalogCategory? Function()? selectedCategory,
  }) {
    return CatalogLoaded(
      items: items ?? this.items,
      selectedCategory: selectedCategory != null
          ? selectedCategory()
          : this.selectedCategory,
    );
  }

  @override
  List<Object?> get props => [items, selectedCategory];
}

final class CatalogError extends CatalogState {
  const CatalogError(this.message);
  final String message;
  @override List<Object?> get props => [message];
}

// Cubit
class CatalogCubit extends Cubit<CatalogState> {
  CatalogCubit(this._getCatalogItems, this.salonId)
      : super(const CatalogInitial());

  final GetCatalogItems _getCatalogItems;
  final String salonId;

  Future<void> loadAll() async {
    emit(const CatalogLoading());
    try {
      final items = await _getCatalogItems(salonId);
      if (!isClosed) {
        emit(CatalogLoaded(items: items, selectedCategory: null));
      }
    } catch (_) {
      if (!isClosed) emit(const CatalogError(AppStrings.errorLoading));
    }
  }

  void filterByCategory(CatalogCategory? category) {
    if (state is! CatalogLoaded) return;
    final current = state as CatalogLoaded;
    emit(current.copyWith(selectedCategory: () => category));
  }
}
