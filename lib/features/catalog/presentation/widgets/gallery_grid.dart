import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:shimmer/shimmer.dart';
import '../../domain/entities/catalog_item_entity.dart';
import '../../../../../../core/constants/app_colors.dart';

class GalleryGrid extends StatelessWidget {
  const GalleryGrid({
    super.key,
    required this.items,
    this.selectedId,
    this.onItemTap,
  });

  final List<CatalogItemEntity> items;

  /// Müşterinin seçtiği model; çerçeve ve işaretle gösterilir.
  final String? selectedId;
  final void Function(CatalogItemEntity)? onItemTap;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.photo_library_outlined, color: AppColors.textMuted, size: 48),
            SizedBox(height: 12),
            Text('Bu kategoride henüz görsel yok.',
                style: TextStyle(color: AppColors.textMuted)),
          ],
        ),
      );
    }

    return MasonryGridView.count(
      crossAxisCount: 2,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      padding: const EdgeInsets.all(12),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return _GalleryCard(
          item: item,
          isSelected: item.id == selectedId,
          onTap: () => onItemTap?.call(item),
        );
      },
    );
  }
}

class _GalleryCard extends StatelessWidget {
  const _GalleryCard({
    required this.item,
    required this.isSelected,
    this.onTap,
  });
  final CatalogItemEntity item;
  final bool isSelected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: AppColors.bgCard,
        ),
        // Çerçeve içeriğin üstüne çizilir; seçim kart boyutunu değiştirmez.
        foregroundDecoration: isSelected
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.primary, width: 3),
              )
            : null,
        clipBehavior: Clip.hardEdge,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image
            if (item.hasImage)
              AspectRatio(
                aspectRatio: 0.85,
                child: CachedNetworkImage(
                  imageUrl: item.imageUrl!,
                  fit: BoxFit.cover,
                  placeholder: (_, __) => Shimmer.fromColors(
                    baseColor: AppColors.bgCard,
                    highlightColor: AppColors.bgCardLight,
                    child: Container(color: AppColors.bgCard),
                  ),
                  errorWidget: (_, __, ___) => Container(
                    color: AppColors.bgCard,
                    child: const Center(
                      child: Icon(Icons.image_not_supported_outlined,
                          color: AppColors.textMuted),
                    ),
                  ),
                ),
              )
            else
              AspectRatio(
                aspectRatio: 0.85,
                child: Container(
                  color: AppColors.bgCardLight,
                  child: const Center(
                    child: Icon(Icons.content_cut,
                        color: AppColors.primary, size: 40),
                  ),
                ),
              ),
            // Info
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.title,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isSelected)
                        const Icon(Icons.check_circle,
                            color: AppColors.primary, size: 16),
                    ],
                  ),
                  if (item.formattedPrice != null) ...
                    [
                      const SizedBox(height: 2),
                      Text(
                        item.formattedPrice!,
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
