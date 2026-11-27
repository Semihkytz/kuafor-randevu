import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../shared/widgets/load_error.dart';
import '../../../salon/domain/entities/salon_entity.dart';
import '../../../service/presentation/bloc/service_list_cubit.dart';
import '../../domain/entities/catalog_item_entity.dart';
import '../bloc/catalog_cubit.dart';
import '../widgets/gallery_grid.dart';
import '../widgets/price_list_card.dart';
import '../widgets/product_showcase.dart';

/// Salon sayfası: katalog, fiyat listesi ve randevuya geçiş.
class CatalogScreen extends StatelessWidget {
  const CatalogScreen({
    super.key,
    required this.salon,
    this.koltukId,
    required this.onBook,
    required this.onBack,
    required this.onStaffLogin,
  });

  final SalonEntity salon;

  /// Koltuktaki etiketten (NFC/QR) gelindiyse koltuk numarası.
  final String? koltukId;

  /// Randevuya geçiş; model seçildiyse adıyla.
  final void Function(String? styleName) onBook;
  final VoidCallback onBack;
  final VoidCallback onStaffLogin;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => sl<CatalogCubit>(param1: salon.id)..loadAll(),
        ),
        BlocProvider(
          create: (_) => sl<ServiceListCubit>(param1: salon.id)..load(),
        ),
      ],
      child: CatalogView(
        salon: salon,
        koltukId: koltukId,
        onBook: onBook,
        onBack: onBack,
        onStaffLogin: onStaffLogin,
      ),
    );
  }
}

/// [CatalogCubit] ve [ServiceListCubit] ister.
class CatalogView extends StatefulWidget {
  const CatalogView({
    super.key,
    required this.salon,
    this.koltukId,
    required this.onBook,
    required this.onBack,
    required this.onStaffLogin,
  });

  final SalonEntity salon;
  final String? koltukId;
  final void Function(String? styleName) onBook;
  final VoidCallback onBack;
  final VoidCallback onStaffLogin;

  @override
  State<CatalogView> createState() => _CatalogViewState();
}

class _CatalogViewState extends State<CatalogView>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  CatalogItemEntity? _selected;

  final _tabs = const [
    Tab(text: AppStrings.allCategories),
    Tab(text: AppStrings.categoryClassic),
    Tab(text: AppStrings.categoryFade),
    Tab(text: AppStrings.categoryBeard),
    Tab(text: AppStrings.categorySpecial),
    Tab(text: AppStrings.priceList),
    Tab(text: AppStrings.categoryProduct),
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabs.length, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  /// Aynı modele ikinci dokunuş seçimi kaldırır.
  void _toggle(CatalogItemEntity item) => setState(
        () => _selected = _selected?.id == item.id ? null : item,
      );

  void _wantStyle() {
    final selected = _selected;
    if (selected == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text(AppStrings.pickStyleFirst)),
        );
      return;
    }
    widget.onBook(selected.title);
  }

  @override
  Widget build(BuildContext context) {
    final koltuk = widget.koltukId;
    final subtitle = [
      widget.salon.area,
      if (koltuk != null) 'Koltuk #$koltuk',
    ].where((text) => text.isNotEmpty).join(' · ');

    return Scaffold(
      backgroundColor: AppColors.bgDark,
      body: NestedScrollView(
        headerSliverBuilder: (_, __) => [
          SliverAppBar(
            pinned: true,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              tooltip: AppStrings.findBarber,
              onPressed: widget.onBack,
            ),
            title: Column(
              children: [
                Text(
                  widget.salon.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: AppColors.primary, fontSize: 18),
                ),
                if (subtitle.isNotEmpty)
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textMuted, fontSize: 11,
                    ),
                  ),
              ],
            ),
            actions: [
              IconButton(
                onPressed: widget.onStaffLogin,
                icon: const Icon(Icons.manage_accounts_outlined),
                tooltip: AppStrings.barberLogin,
              )
            ],
            bottom: TabBar(
              controller: _tabController,
              isScrollable: true,
              indicatorColor: AppColors.primary,
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.textSecondary,
              tabs: _tabs,
              tabAlignment: TabAlignment.start,
            ),
          ),
        ],
        body: BlocBuilder<CatalogCubit, CatalogState>(
          builder: (context, state) {
            if (state is CatalogError) {
              return LoadError(
                message: state.message,
                onRetry: () => context.read<CatalogCubit>().loadAll(),
              );
            }

            if (state is! CatalogLoaded) {
              return const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              );
            }

            Widget gallery(CatalogCategory? category) => GalleryGrid(
                  // "Tümü" ürünleri de içerir; ürün model olarak seçilemez.
                  items: category == null
                      ? state.items
                      : state.items
                          .where((i) => i.category == category)
                          .toList(),
                  selectedId: _selected?.id,
                  onItemTap: (item) {
                    if (item.category != CatalogCategory.product) {
                      _toggle(item);
                    }
                  },
                );

            return TabBarView(
              controller: _tabController,
              children: [
                gallery(null),
                gallery(CatalogCategory.classic),
                gallery(CatalogCategory.fade),
                gallery(CatalogCategory.beard),
                gallery(CatalogCategory.special),
                const _PriceTab(),
                ProductShowcase(
                  products: state.items
                      .where((i) => i.category == CatalogCategory.product)
                      .toList(),
                ),
              ],
            );
          },
        ),
      ),
      // ── Fixed bottom action bar ──────────────────────────────────────
      bottomNavigationBar: _BottomActionBar(
        selectedTitle: _selected?.title,
        onWantStyle: _wantStyle,
        onBookNow: () => widget.onBook(null),
      ),
    );
  }
}

class _PriceTab extends StatelessWidget {
  const _PriceTab();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ServiceListCubit, ServiceListState>(
      builder: (context, state) => switch (state) {
        ServiceListLoading() => const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          ),
        ServiceListError() => LoadError(
            message: AppStrings.servicesFailed,
            onRetry: () => context.read<ServiceListCubit>().load(),
          ),
        ServiceListLoaded(:final services) =>
          PriceListCard(services: services),
      },
    );
  }
}

class _BottomActionBar extends StatelessWidget {
  const _BottomActionBar({
    required this.selectedTitle,
    required this.onWantStyle,
    required this.onBookNow,
  });

  final String? selectedTitle;
  final VoidCallback onWantStyle;
  final VoidCallback onBookNow;

  @override
  Widget build(BuildContext context) {
    final selected = selectedTitle;
    return Container(
      padding: EdgeInsets.fromLTRB(
        16, 12, 16, MediaQuery.of(context).padding.bottom + 12,
      ),
      decoration: const BoxDecoration(
        color: AppColors.bgSheet,
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (selected != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                AppStrings.styleNote(selected),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onWantStyle,
                  icon: const Icon(Icons.style_outlined, size: 18),
                  label: const Text(AppStrings.wantThisStyle),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    side: BorderSide(
                      color: selected == null
                          ? AppColors.divider
                          : AppColors.primary,
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: onBookNow,
                  icon: const Icon(Icons.calendar_today_outlined, size: 16),
                  label: const Text(AppStrings.bookNow),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
