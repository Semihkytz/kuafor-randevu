import 'package:flutter/material.dart';
import '../../../../../core/constants/app_colors.dart';
import '../../../service/domain/entities/service_entity.dart';

class PriceListCard extends StatelessWidget {
  const PriceListCard({super.key, required this.services});
  final List<ServiceEntity> services;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: services.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final service = services[index];
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              // Role badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _badgeColor(service.assignedRole).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: _badgeColor(service.assignedRole).withValues(alpha: 0.4),
                  ),
                ),
                child: Text(
                  service.assignedRole.label,
                  style: TextStyle(
                    color: _badgeColor(service.assignedRole),
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Name
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      service.name,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w500,
                        fontSize: 15,
                      ),
                    ),
                    if (service.description != null) ...
                      [
                        const SizedBox(height: 2),
                        Text(
                          service.description!,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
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
              // Price
              Text(
                service.formattedPrice,
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Color _badgeColor(ServiceRole role) {
    return switch (role) {
      ServiceRole.master => AppColors.masterBadge,
      ServiceRole.apprentice => AppColors.apprenticeBadge,
      ServiceRole.both => AppColors.accent,
    };
  }
}
