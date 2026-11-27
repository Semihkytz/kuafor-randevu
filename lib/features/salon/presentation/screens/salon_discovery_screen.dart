import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../shared/widgets/load_error.dart';
import '../../domain/entities/salon_entity.dart';
import '../../domain/services/salon_availability.dart';
import '../bloc/salon_discovery_cubit.dart';

/// Açılış ekranı: yakındaki berberleri ilk boş saatleriyle gösterir.
/// [SalonDiscoveryCubit] ister.
class SalonDiscoveryScreen extends StatefulWidget {
  const SalonDiscoveryScreen({
    super.key,
    required this.onSelect,
    required this.onBook,
    required this.onStaffLogin,
    this.onDirections,
    this.onCall,
    this.onAddSalon,
  });

  /// Berber: "Salonunu ekle"; null ise düğme gösterilmez.
  final VoidCallback? onAddSalon;

  /// Salon sayfası.
  final void Function(SalonEntity) onSelect;

  /// Randevu ekranı; [date] ilk boş saatin günü (yoksa null).
  final void Function(SalonEntity salon, DateTime? date) onBook;
  final VoidCallback onStaffLogin;

  /// Haritada yol tarifi; null ise düğme gösterilmez.
  final void Function(SalonEntity)? onDirections;

  /// Salonu telefonla arama; null ise düğme gösterilmez.
  final void Function(SalonEntity)? onCall;

  @override
  State<SalonDiscoveryScreen> createState() => _SalonDiscoveryScreenState();
}

class _SalonDiscoveryScreenState extends State<SalonDiscoveryScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgDark,
      appBar: AppBar(
        title: const Text(AppStrings.findBarber),
        actions: [
          if (widget.onAddSalon != null)
            IconButton(
              icon: const Icon(Icons.add_business_outlined),
              tooltip: AppStrings.addYourSalon,
              onPressed: widget.onAddSalon,
            ),
          IconButton(
            icon: const Icon(Icons.manage_accounts_outlined),
            tooltip: AppStrings.barberLogin,
            onPressed: widget.onStaffLogin,
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: BlocConsumer<SalonDiscoveryCubit, SalonDiscoveryState>(
              listenWhen: (previous, current) =>
                  current.locationMessage != null &&
                  previous.locationMessage != current.locationMessage,
              listener: (context, state) {
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(content: Text(state.locationMessage!)),
                  );
              },
              builder: (context, state) => RefreshIndicator(
                color: AppColors.primary,
                onRefresh: context.read<SalonDiscoveryCubit>().refresh,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(child: _header(context, state)),
                    ..._results(context, state),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, SalonDiscoveryState state) {
    final cubit = context.read<SalonDiscoveryCubit>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            onSubmitted: cubit.search,
            style: const TextStyle(color: AppColors.textPrimary),
            decoration: InputDecoration(
              hintText: AppStrings.searchSalonHint,
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                icon: const Icon(Icons.arrow_forward),
                tooltip: AppStrings.search,
                onPressed: () => cubit.search(_search.text),
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.bgDark,
              minimumSize: const Size.fromHeight(52),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            onPressed: state.locating ? null : cubit.findFreeNow,
            icon: state.locating
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.bolt),
            label: const Tooltip(
              message: AppStrings.findFreeNowHint,
              child: Text(AppStrings.findFreeNow),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ChoiceChip(
                label: const Text(AppStrings.sortNearest),
                selected: state.sort == SalonSort.nearest,
                labelStyle: _chipLabel(state.sort == SalonSort.nearest),
                checkmarkColor: AppColors.bgDark,
                onSelected: (_) => cubit.setSort(SalonSort.nearest),
              ),
              ChoiceChip(
                label: const Text(AppStrings.sortSoonest),
                selected: state.sort == SalonSort.soonest,
                labelStyle: _chipLabel(state.sort == SalonSort.soonest),
                checkmarkColor: AppColors.bgDark,
                onSelected: (_) => cubit.setSort(SalonSort.soonest),
              ),
              FilterChip(
                label: const Text(AppStrings.onlyToday),
                selected: state.onlyToday,
                labelStyle: _chipLabel(state.onlyToday),
                checkmarkColor: AppColors.bgDark,
                onSelected: cubit.setOnlyToday,
              ),
              ActionChip(
                avatar: const Icon(Icons.near_me_outlined, size: 18),
                label: Text(
                  state.location == null
                      ? AppStrings.showNearest
                      : AppStrings.refreshLocation,
                ),
                onPressed: state.locating ? null : cubit.findNearest,
              ),
            ],
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }

  /// Seçili çip altın zeminli; yazı koyu olmalı ki okunsun.
  TextStyle _chipLabel(bool selected) => TextStyle(
        color: selected ? AppColors.bgDark : AppColors.textPrimary,
        fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
      );

  List<Widget> _results(BuildContext context, SalonDiscoveryState state) {
    final cubit = context.read<SalonDiscoveryCubit>();
    Widget fill(Widget child) =>
        SliverFillRemaining(hasScrollBody: false, child: child);

    if (state.loading) {
      return [
        fill(const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        )),
      ];
    }
    if (state.failed) {
      return [
        fill(LoadError(
          message: AppStrings.salonsFailed,
          onRetry: cubit.load,
        )),
      ];
    }

    final salons = state.visibleSalons;
    if (salons.isEmpty) {
      final filtered = state.onlyToday && state.salons.isNotEmpty;
      return [
        fill(Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                filtered
                    ? AppStrings.noSalonsToday
                    : state.search.isEmpty
                        ? AppStrings.noSalons
                        : AppStrings.noSalonsMatch,
                style: const TextStyle(color: AppColors.textMuted),
              ),
              if (filtered)
                TextButton(
                  onPressed: () => cubit.setOnlyToday(false),
                  child: const Text(AppStrings.showAllDays),
                ),
            ],
          ),
        )),
      ];
    }

    final now = state.checkedAt ?? DateTime.now();
    return [
      SliverPadding(
        padding: const EdgeInsets.all(16),
        sliver: SliverList.separated(
          itemCount: salons.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final salon = salons[index];
            final bookable = salon.bookingEnabled;
            return _SalonCard(
              salon: salon,
              now: now,
              // Rehber salonunun sayfası ve randevusu yok.
              onTap: bookable ? () => widget.onSelect(salon) : null,
              onBook: bookable
                  ? () => widget.onBook(salon, salon.nextFreeAt)
                  : null,
              onDirections: widget.onDirections == null ||
                      SalonAvailability.directionsUri(salon) == null
                  ? null
                  : () => widget.onDirections!(salon),
              onCall: bookable ||
                      widget.onCall == null ||
                      SalonAvailability.phoneUri(salon) == null
                  ? null
                  : () => widget.onCall!(salon),
            );
          },
        ),
      ),
    ];
  }
}

class _SalonCard extends StatelessWidget {
  const _SalonCard({
    required this.salon,
    required this.now,
    this.onTap,
    this.onBook,
    this.onDirections,
    this.onCall,
  });

  final SalonEntity salon;
  final DateTime now;

  /// Salon sayfası; rehber salonunda null.
  final VoidCallback? onTap;

  /// Randevu; rehber salonunda null.
  final VoidCallback? onBook;
  final VoidCallback? onDirections;
  final VoidCallback? onCall;

  @override
  Widget build(BuildContext context) {
    final details = [salon.area, salon.address ?? '']
        .where((text) => text.isNotEmpty)
        .join(' · ');
    final distance = salon.formattedDistance;
    final travel = SalonAvailability.travelLabel(salon);
    final price = SalonAvailability.priceLabel(salon);
    final freeToday = salon.freeSlotsToday;
    final hours = salon.bookingEnabled
        ? null
        : SalonAvailability.openingHoursLabel(salon);
    final buttons = <Widget>[
      if (onBook != null)
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.bgDark,
          ),
          onPressed: onBook,
          child: const Text(AppStrings.bookSalon),
        ),
      if (onCall != null)
        OutlinedButton.icon(
          onPressed: onCall,
          icon: const Icon(Icons.call, size: 18),
          label: const Text(AppStrings.callSalon),
        ),
      if (onDirections != null)
        OutlinedButton.icon(
          onPressed: onDirections,
          icon: const Icon(Icons.directions, size: 18),
          label: const Text(AppStrings.directions),
        ),
    ];

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2, right: 10),
                    child: Icon(
                      Icons.content_cut,
                      color: salon.bookingEnabled
                          ? AppColors.primary
                          : AppColors.textMuted,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      salon.name,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  if (distance != null)
                    Text(
                      distance,
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                ],
              ),
              if (details.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 34, top: 2),
                  child: Text(
                    details,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _AvailabilityBadge(salon: salon, now: now),
                  if (freeToday != null && freeToday > 0)
                    _Info(Icons.event_available,
                        AppStrings.freeSlotsToday(freeToday)),
                  if (travel != null)
                    _Info(
                      travel.startsWith('Yürü')
                          ? Icons.directions_walk
                          : Icons.directions_car,
                      travel,
                    ),
                  if (price != null) _Info(Icons.sell_outlined, price),
                  if (hours != null) _Info(Icons.access_time, hours),
                ],
              ),
              if (buttons.isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (var i = 0; i < buttons.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(child: buttons[i]),
                    ],
                  ],
                ),
              ],
              if (salon.fromDirectory)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    AppStrings.osmAttribution,
                    style: TextStyle(color: AppColors.textMuted, fontSize: 11),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AvailabilityBadge extends StatelessWidget {
  const _AvailabilityBadge({required this.salon, required this.now});

  final SalonEntity salon;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final label = SalonAvailability.nextFreeLabel(salon, now);
    final soon = SalonAvailability.isSoon(salon, now);
    final color = label == null
        ? AppColors.textMuted
        : soon
            ? AppColors.statusCompleted
            : AppColors.primary;
    final text = !salon.bookingEnabled
        ? AppStrings.noOnlineBooking
        : label == null
            ? AppStrings.noFreeSlots
            : soon
                ? AppStrings.freeNow(label.split(' ').last)
                : AppStrings.freeAt(label);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(soon ? Icons.bolt : Icons.schedule, size: 15, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: AppColors.textSecondary),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
