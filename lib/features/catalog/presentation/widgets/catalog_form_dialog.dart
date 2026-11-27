import 'package:flutter/material.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../shared/widgets/form_dialog.dart';
import '../../domain/entities/catalog_item_draft.dart';
import '../../domain/entities/catalog_item_entity.dart';
import '../../domain/services/catalog_form_validator.dart';

/// Katalog kaydı ekleme / düzenleme penceresi.
class CatalogFormDialog extends StatefulWidget {
  const CatalogFormDialog({
    super.key,
    this.item,
    this.initialCategory = CatalogCategory.classic,
    required this.onSave,
  });

  /// `null` ise yeni kayıt.
  final CatalogItemEntity? item;

  /// Yeni kayıtta seçili gelen kategori.
  final CatalogCategory initialCategory;

  /// Başarılıysa `null` döner ve pencere kapanır; değilse mesaj gösterilir.
  final Future<String?> Function(CatalogItemDraft draft) onSave;

  @override
  State<CatalogFormDialog> createState() => _CatalogFormDialogState();
}

class _CatalogFormDialogState extends State<CatalogFormDialog> {
  late final _title = TextEditingController(text: widget.item?.title);
  late final _description =
      TextEditingController(text: widget.item?.description);
  late final _imageUrl = TextEditingController(text: widget.item?.imageUrl);
  late final _price = TextEditingController(
    text: switch (widget.item?.price) {
      final price? => CatalogFormValidator.formatPrice(price),
      null => null,
    },
  );
  late CatalogCategory _category =
      widget.item?.category ?? widget.initialCategory;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _imageUrl.dispose();
    _price.dispose();
    super.dispose();
  }

  static String? _optional(TextEditingController controller) {
    final text = controller.text.trim();
    return text.isEmpty ? null : text;
  }

  Future<String?> _save() {
    return widget.onSave(
      CatalogItemDraft(
        category: _category,
        title: _title.text.trim(),
        description: _optional(_description),
        imageUrl: _optional(_imageUrl),
        // Geçersiz girdi doğrulayıcıdan geçemez; `null` yalnızca boşsa gelir.
        price: CatalogFormValidator.parsePrice(_price.text),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FormDialog(
      title: widget.item == null
          ? AppStrings.addCatalogItem
          : AppStrings.editCatalogItem,
      onSave: _save,
      children: [
        ChoiceRow<CatalogCategory>(
          values: CatalogCategory.values,
          selected: _category,
          label: (category) => category.label,
          onSelected: (category) => setState(() => _category = category),
        ),
        const SizedBox(height: 12),
        TextFormField(
          key: const Key('catalog-title'),
          controller: _title,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: AppStrings.catalogTitle,
          ),
          validator: CatalogFormValidator.title,
        ),
        const SizedBox(height: 12),
        TextFormField(
          key: const Key('catalog-description'),
          controller: _description,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: AppStrings.serviceDescription,
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          key: const Key('catalog-price'),
          controller: _price,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: AppStrings.optionalPrice,
            suffixText: '₺',
          ),
          validator: CatalogFormValidator.price,
        ),
        const SizedBox(height: 12),
        TextFormField(
          key: const Key('catalog-image-url'),
          controller: _imageUrl,
          keyboardType: TextInputType.url,
          autocorrect: false,
          decoration: const InputDecoration(
            labelText: AppStrings.imageUrl,
            helperText: AppStrings.imageUrlNote,
            helperMaxLines: 3,
          ),
          validator: CatalogFormValidator.imageUrl,
        ),
      ],
    );
  }
}
