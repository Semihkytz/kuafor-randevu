import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../bloc/admin_access_cubit.dart';

/// Panel bölümleri. Menü ve ana sayfa kartları bu listeden üretilir.
enum AdminSection {
  home('/admin', AppStrings.adminHome, Icons.dashboard_outlined),
  salon('/admin/salon', AppStrings.salonSection, Icons.storefront_outlined),
  services('/admin/services', AppStrings.services, Icons.content_cut),
  staff('/admin/staff', AppStrings.staffSection, Icons.people_outline),
  catalog(
    '/admin/catalog',
    AppStrings.catalog,
    Icons.photo_library_outlined,
  );

  const AdminSection(this.path, this.label, this.icon);

  final String path;
  final String label;
  final IconData icon;
}

/// Panel kabuğu: yetki kapısı + menü. Geniş ekranda yan menü, telefonda alt
/// menü.
///
/// [builder] yalnızca yetki onaylandıktan sonra çağrılır; yetkisiz kullanıcı
/// için bölüm ekranı hiç kurulmaz. [AdminAccessCubit] üstten sağlanır.
class AdminShell extends StatelessWidget {
  const AdminShell({
    super.key,
    required this.section,
    required this.onSelect,
    required this.onExit,
    required this.builder,
    this.exitTooltip = AppStrings.backToDashboard,
    this.subPage = false,
  });

  static const wideBreakpoint = 720.0;

  final AdminSection section;
  final ValueChanged<AdminSection> onSelect;

  /// Üst çubuktaki geri düğmesi: bölümlerde günlük akışa, alt sayfada bölüme
  /// döner.
  final VoidCallback onExit;
  final String exitTooltip;

  /// Bölümün alt sayfası: menüde bulunulan bölüme dokunmak da [onSelect] çağırır.
  final bool subPage;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AdminAccessCubit, AdminAccessState>(
      builder: (context, state) {
        final granted = state is AdminAccessGranted;
        final wide = MediaQuery.sizeOf(context).width >= wideBreakpoint;

        return Scaffold(
          backgroundColor: AppColors.bgDark,
          appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              tooltip: exitTooltip,
              onPressed: onExit,
            ),
            title: Text(granted ? section.label : AppStrings.adminPanel),
          ),
          body: switch (state) {
            AdminAccessChecking() => const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
            AdminAccessDenied() => const _Notice(
                icon: Icons.lock_outline,
                message: AppStrings.adminDenied,
              ),
            AdminAccessError() => _Notice(
                icon: Icons.error_outline,
                message: AppStrings.adminCheckFailed,
                onRetry: () => context.read<AdminAccessCubit>().check(),
              ),
            AdminAccessGranted() => Row(
                children: [
                  if (wide) ...[
                    NavigationRail(
                      backgroundColor: AppColors.bgCard,
                      labelType: NavigationRailLabelType.all,
                      selectedIndex: section.index,
                      onDestinationSelected: _select,
                      destinations: [
                        for (final s in AdminSection.values)
                          NavigationRailDestination(
                            icon: Icon(s.icon),
                            label: Text(s.label),
                          ),
                      ],
                    ),
                    const VerticalDivider(width: 1),
                  ],
                  // Anahtar: genişlik değişip menü yer değiştirirken bölüm
                  // ekranı (ve açık formun bağlı olduğu durum) yeniden
                  // kurulmasın.
                  Expanded(
                    key: const ValueKey('admin-content'),
                    child: _content(),
                  ),
                ],
              ),
          },
          bottomNavigationBar: granted && !wide
              ? NavigationBar(
                  backgroundColor: AppColors.bgCard,
                  selectedIndex: section.index,
                  onDestinationSelected: _select,
                  destinations: [
                    for (final s in AdminSection.values)
                      NavigationDestination(icon: Icon(s.icon), label: s.label),
                  ],
                )
              : null,
        );
      },
    );
  }

  /// Çok geniş ekranda bölüm ortalanır ve okunur genişlikte kalır.
  Widget _content() {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: SizedBox.expand(child: Builder(builder: builder)),
      ),
    );
  }

  void _select(int index) {
    final target = AdminSection.values[index];
    if (target != section || subPage) onSelect(target);
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.message, this.onRetry});

  final IconData icon;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: AppColors.textMuted, size: 56),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: onRetry,
                child: const Text(AppStrings.retry),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
