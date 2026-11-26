import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/di/injection_container.dart';
import '../../../service/data/repositories/service_repository_impl.dart';
import '../../../service/domain/entities/service_entity.dart';
import '../../domain/entities/catalog_item_entity.dart';
import '../bloc/catalog_cubit.dart';
import '../widgets/gallery_grid.dart';
import '../widgets/price_list_card.dart';
import '../widgets/product_showcase.dart';

class CatalogScreen extends StatelessWidget {
  const CatalogScreen({super.key, required this.koltukId});
  final String koltukId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<CatalogCubit>()..loadAll(),
      child: _CatalogView(koltukId: koltukId),
    );
  }
}

class _CatalogView extends StatefulWidget {
  const _CatalogView({required this.koltukId});
  final String koltukId;

  @override
  State<_CatalogView> createState() => _CatalogViewState();
}

class _CatalogViewState extends State<_CatalogView>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<ServiceEntity> _services = [];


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
    _loadServices();
  }

  Future<void> _loadServices() async {
    try {
      final repo = ServiceRepositoryImpl(Supabase.instance.client);
      final services = await repo.getServices();
      if (mounted) setState(() => _services = services.cast<ServiceEntity>());
    } catch (_) {}
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgDark,
      body: NestedScrollView(
        headerSliverBuilder: (_, __) => [
          SliverAppBar(
            pinned: true,
            title: Column(
              children: [
                const Text(
                  '✂ Kuaför',
                  style: TextStyle(color: AppColors.primary, fontSize: 18),
                ),
                Text(
                  'Koltuk #${widget.koltukId}',
                  style: const TextStyle(
                    color: AppColors.textMuted, fontSize: 11,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                onPressed: () => context.go('/dashboard'),
                icon: const Icon(Icons.manage_accounts_outlined),
                tooltip: 'Yönetim',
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
            if (state is CatalogLoading) {
              return const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              );
            }

            if (state is CatalogError) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline, color: AppColors.statusCancelled),
                    const SizedBox(height: 8),
                    Text(state.message,
                        style: const TextStyle(color: AppColors.textSecondary)),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () =>
                          context.read<CatalogCubit>().loadAll(),
                      child: const Text(AppStrings.retry),
                    ),
                  ],
                ),
              );
            }

            if (state is! CatalogLoaded) return const SizedBox.shrink();

            return TabBarView(
              controller: _tabController,
              children: [
                GalleryGrid(items: state.items),
                GalleryGrid(items: state.items.where((i) => i.category == CatalogCategory.classic).toList()),
                GalleryGrid(items: state.items.where((i) => i.category == CatalogCategory.fade).toList()),
                GalleryGrid(items: state.items.where((i) => i.category == CatalogCategory.beard).toList()),
                GalleryGrid(items: state.items.where((i) => i.category == CatalogCategory.special).toList()),
                PriceListCard(services: _services),
                ProductShowcase(
                  products: state.items.where((i) => i.category == CatalogCategory.product).toList(),
                ),
              ],
            );
          },
        ),
      ),
      // ── Fixed bottom action bar ──────────────────────────────────────
      bottomNavigationBar: _BottomActionBar(koltukId: widget.koltukId),
    );
  }
}

class _BottomActionBar extends StatelessWidget {
  const _BottomActionBar({required this.koltukId});
  final String koltukId;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        16, 12, 16, MediaQuery.of(context).padding.bottom + 12,
      ),
      decoration: const BoxDecoration(
        color: AppColors.bgSheet,
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => context.go('/book'),
              icon: const Icon(Icons.style_outlined, size: 18),
              label: const Text(AppStrings.wantThisStyle),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.textPrimary,
                side: const BorderSide(color: AppColors.divider),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: ElevatedButton.icon(
              onPressed: () => context.go('/book'),
              icon: const Icon(Icons.calendar_today_outlined, size: 16),
              label: const Text(AppStrings.bookNow),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
