import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../service/domain/entities/service_entity.dart';

class ServiceSelector extends StatelessWidget {
  const ServiceSelector({
    super.key,
    required this.services,
    required this.selected,
    required this.onSelect,
  });

  final List<ServiceEntity> services;
  final ServiceEntity? selected;
  final void Function(ServiceEntity) onSelect;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: services.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final service = services[index];
        final isSelected = selected?.id == service.id;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: isSelected ? AppColors.primary.withValues(alpha: 0.1) : AppColors.bgCard,
            border: Border.all(
              color: isSelected ? AppColors.primary : AppColors.divider,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => onSelect(service),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  // Role badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _roleColor(service.assignedRole).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      service.assignedRole.label,
                      style: TextStyle(
                        color: _roleColor(service.assignedRole),
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          service.name,
                          style: TextStyle(
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                        if (service.description != null)
                          Text(
                            service.description!,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(Icons.timer_outlined,
                                size: 12, color: AppColors.textMuted),
                            const SizedBox(width: 3),
                            Text(
                              service.formattedDuration,
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Text(
                    service.formattedPrice,
                    style: TextStyle(
                      color: isSelected ? AppColors.primary : AppColors.textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  if (isSelected) ...
                    [
                      const SizedBox(width: 8),
                      const Icon(Icons.check_circle,
                          color: AppColors.primary, size: 20),
                    ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Color _roleColor(ServiceRole role) {
    switch (role) {
      case ServiceRole.master: return AppColors.masterBadge;
      case ServiceRole.apprentice: return AppColors.apprenticeBadge;
      case ServiceRole.both: return AppColors.accent;
    }
  }
}
