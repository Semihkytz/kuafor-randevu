import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/form_dialog.dart';
import '../../../../shared/widgets/load_error.dart';
import '../../domain/entities/catalog_item_entity.dart';
import '../../domain/services/catalog_form_validator.dart';
import '../bloc/catalog_admin_cubit.dart';
import '../widgets/catalog_form_dialog.dart';

/// Panelin "Katalog" bölümü. [CatalogAdminCubit] üstten sağlanır; üst çubuk ve
/// menü panel kabuğundadır.
class CatalogAdminScreen extends StatefulWidget {
  const CatalogAdminScreen({super.key});

  @override
  State<CatalogAdminScreen> createState() => _CatalogAdminScreenState();
}

class _CatalogAdminScreenState extends State<CatalogAdminScreen> {
  CatalogCategory _category = CatalogCategory.classic;

  void _openForm([CatalogItemEntity? item]) {
    final cubit = context.read<CatalogAdminCubit>();
    showDialog<void>(
      context: context,
      // Kayıt sürerken dışarı dokunmak girilenleri kaybettirmesin.
      barrierDismissible: false,
      builder: (_) => CatalogFormDialog(
        item: item,
        initialCategory: _category,
        onSave: (draft) async {
          final error = item == null
              ? await cubit.create(draft)
              : await cubit.update(item, draft);
          // Kaydedilen kayıt görünür kalsın.
          if (error == null && mounted) {
            setState(() => _category = draft.category);
          }
          return error;
        },
      ),
    );
  }

  Future<void> _confirmDelete(CatalogItemEntity item) async {
    final cubit = context.read<CatalogAdminCubit>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.bgCard,
        title: Text(
          AppStrings.deleteCatalogItemTitle(item.title),
          style: const TextStyle(color: AppColors.textPrimary),
        ),
        content: const Text(
          AppStrings.deleteCatalogItemNote,
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(
              AppStrings.cancel,
              style: TextStyle(color: AppColors.textMuted),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(AppStrings.delete),
          ),
        ],
      ),
    );
    if (confirmed == true && !cubit.isClosed) {
      await cubit.delete(item.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<CatalogAdminCubit, CatalogAdminState>(
      listener: (context, state) {
        if (state is CatalogAdminLoaded && state.message != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.message!),
              backgroundColor: AppColors.statusCancelled,
            ),
          );
        }
      },
      builder: (context, state) {
        return switch (state) {
          CatalogAdminLoading() => const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
          CatalogAdminError(:final message) => LoadError(
              message: message,
              onRetry: () => context.read<CatalogAdminCubit>().load(),
            ),
          CatalogAdminLoaded() => _list(state),
        };
      },
    );
  }

  Widget _list(CatalogAdminLoaded state) {
    final cubit = context.read<CatalogAdminCubit>();
    final items = state.inCategory(_category);
    final busy = state.busy;

    return Column(
      children: [
        SizedBox(
          height: 4,
          child: busy
              ? const LinearProgressIndicator(color: AppColors.primary)
              : null,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: ChoiceRow<CatalogCategory>(
            values: CatalogCategory.values,
            selected: _category,
            label: (category) => category.label,
            onSelected: (category) => setState(() => _category = category),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: ElevatedButton.icon(
            onPressed: busy ? null : _openForm,
            icon: const Icon(Icons.add),
            label: const Text(AppStrings.addCatalogItem),
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? const Center(
                  child: Text(
                    AppStrings.noCatalogItems,
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 16),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return _CatalogTile(
                      key: ValueKey(item.id),
                      item: item,
                      onVisible: busy
                          ? null
                          : (value) =>
                              cubit.setVisible(item.id, isVisible: value),
                      onMoveUp: busy || index == 0
                          ? null
                          : () => cubit.move(item.id, -1),
                      onMoveDown: busy || index == items.length - 1
                          ? null
                          : () => cubit.move(item.id, 1),
                      onEdit: busy ? null : () => _openForm(item),
                      onDelete: busy ? null : () => _confirmDelete(item),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _CatalogTile extends StatelessWidget {
  const _CatalogTile({
    super.key,
    required this.item,
    required this.onVisible,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onEdit,
    required this.onDelete,
  });

  final CatalogItemEntity item;
  final ValueChanged<bool>? onVisible;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  String get _summary {
    final price = item.price;
    return [
      price == null
          ? AppStrings.noPrice
          : '${CatalogFormValidator.formatPrice(price)} ₺',
      if (!item.hasImage) AppStrings.noImage,
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Thumbnail(item: item),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: TextStyle(
                        color: item.isVisible
                            ? AppColors.textPrimary
                            : AppColors.textMuted,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _summary,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          // Dar ekranda düğmeler alt satıra geçer.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Switch(value: item.isVisible, onChanged: onVisible),
                  const SizedBox(width: 8),
                  Text(
                    item.isVisible ? AppStrings.visible : AppStrings.hidden,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: AppStrings.moveUp,
                    icon: const Icon(Icons.arrow_upward),
                    onPressed: onMoveUp,
                  ),
                  IconButton(
                    tooltip: AppStrings.moveDown,
                    icon: const Icon(Icons.arrow_downward),
                    onPressed: onMoveDown,
                  ),
                  IconButton(
                    tooltip: AppStrings.editCatalogItem,
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: onEdit,
                  ),
                  IconButton(
                    tooltip: AppStrings.delete,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: onDelete,
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Adresin açılıp açılmadığı panelde görülsün.
class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.item});
  final CatalogItemEntity item;

  static const _size = 56.0;

  @override
  Widget build(BuildContext context) {
    Widget placeholder(IconData icon) => Container(
          width: _size,
          height: _size,
          color: AppColors.bgCardLight,
          child: Icon(icon, color: AppColors.textMuted),
        );

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: item.hasImage
          ? Image.network(
              item.imageUrl!,
              width: _size,
              height: _size,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) =>
                  placeholder(Icons.broken_image_outlined),
            )
          : placeholder(Icons.photo_outlined),
    );
  }
}
