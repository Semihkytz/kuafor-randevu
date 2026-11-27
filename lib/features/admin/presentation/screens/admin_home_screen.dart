import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../shared/widgets/app_card.dart';
import 'admin_shell.dart';

/// Panelin ana menüsü: her yönetim bölümü için bir kart.
class AdminHomeScreen extends StatelessWidget {
  const AdminHomeScreen({super.key, required this.onSelect});

  final ValueChanged<AdminSection> onSelect;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 12),
      children: [
        for (final section in AdminSection.values)
          if (section != AdminSection.home)
            AppCard(
              onTap: () => onSelect(section),
              child: Row(
                children: [
                  Icon(section.icon, color: AppColors.primary),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      section.label,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: AppColors.textMuted),
                ],
              ),
            ),
      ],
    );
  }
}
