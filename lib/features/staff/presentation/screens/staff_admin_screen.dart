import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/clock_time.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/load_error.dart';
import '../../domain/entities/staff_entity.dart';
import '../../domain/services/booking_staff.dart';
import '../bloc/staff_admin_cubit.dart';
import '../widgets/staff_form_dialog.dart';

/// Panelin "Personel" bölümü. [StaffAdminCubit] üstten sağlanır; üst çubuk ve
/// menü panel kabuğundadır.
class StaffAdminScreen extends StatelessWidget {
  const StaffAdminScreen({super.key, required this.onOpen});

  /// Mesai ve molalar sayfasını açar.
  final ValueChanged<StaffEntity> onOpen;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<StaffAdminCubit, StaffAdminState>(
      listener: (context, state) {
        if (state is StaffAdminLoaded && state.message != null) {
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
          StaffAdminLoading() => const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
          StaffAdminError(:final message) => LoadError(
              message: message,
              onRetry: () => context.read<StaffAdminCubit>().load(),
            ),
          StaffAdminLoaded(:final staff, :final busy) =>
            _StaffList(staff: staff, busy: busy, onOpen: onOpen),
        };
      },
    );
  }
}

void _openForm(BuildContext context) {
  final cubit = context.read<StaffAdminCubit>();
  showDialog<void>(
    context: context,
    // Kayıt sürerken dışarı dokunmak girilenleri kaybettirmesin.
    barrierDismissible: false,
    builder: (_) => StaffFormDialog(onSave: cubit.create),
  );
}

class _StaffList extends StatelessWidget {
  const _StaffList({
    required this.staff,
    required this.busy,
    required this.onOpen,
  });

  final List<StaffEntity> staff;
  final bool busy;
  final ValueChanged<StaffEntity> onOpen;

  @override
  Widget build(BuildContext context) {
    final booking = BookingStaff.from(staff);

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
          child: ElevatedButton.icon(
            onPressed: busy ? null : () => _openForm(context),
            icon: const Icon(Icons.person_add_alt),
            label: const Text(AppStrings.addStaff),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 16),
            children: [
              // Randevu akışı usta olmadan hiçbir hizmete saat göstermez.
              if (booking.master == null)
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Text(
                    AppStrings.noActiveMaster,
                    style: TextStyle(color: AppColors.statusCancelled),
                  ),
                ),
              if (staff.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    AppStrings.noStaff,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                ),
              for (final person in staff)
                _StaffTile(
                  key: ValueKey(person.id),
                  staff: person,
                  takesBookings: booking.includes(person.id),
                  busy: busy,
                  onOpen: () => onOpen(person),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StaffTile extends StatelessWidget {
  const _StaffTile({
    super.key,
    required this.staff,
    required this.takesBookings,
    required this.busy,
    required this.onOpen,
  });

  final StaffEntity staff;
  final bool takesBookings;
  final bool busy;
  final VoidCallback onOpen;

  /// Pasife alma onay ister; aktifleştirme istemez.
  Future<void> _toggle(BuildContext context, bool isActive) async {
    final cubit = context.read<StaffAdminCubit>();
    if (!isActive) {
      final upcoming = cubit.upcomingAppointments(staff.id);
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (_) => _DeactivateDialog(
          staff: staff,
          takesBookings: takesBookings,
          upcoming: upcoming,
        ),
      );
      if (confirmed != true || cubit.isClosed) return;
    }
    await cubit.setActive(staff.id, isActive: isActive);
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: busy ? null : onOpen,
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  staff.name,
                  style: TextStyle(
                    color: staff.isActive
                        ? AppColors.textPrimary
                        : AppColors.textMuted,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.textMuted),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${staff.role.label} · ${ClockTime.short(staff.workingStart)}–'
            '${ClockTime.short(staff.workingEnd)}',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
          // Dar ekranda etiket alt satıra geçer.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Switch(
                    value: staff.isActive,
                    onChanged: busy
                        ? null
                        : (value) => _toggle(context, value),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    staff.isActive ? AppStrings.active : AppStrings.inactive,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              if (staff.isActive)
                Padding(
                  padding: const EdgeInsets.only(right: 8, bottom: 4),
                  child: Text(
                    takesBookings
                        ? AppStrings.takesBookings
                        : AppStrings.takesNoBookings,
                    style: TextStyle(
                      color: takesBookings
                          ? AppColors.primary
                          : AppColors.textMuted,
                      fontSize: 12,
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

class _DeactivateDialog extends StatelessWidget {
  const _DeactivateDialog({
    required this.staff,
    required this.takesBookings,
    required this.upcoming,
  });

  final StaffEntity staff;
  final bool takesBookings;

  /// İleri tarihli randevu sayısı; alınamazsa `null`.
  final Future<int?> upcoming;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(color: AppColors.textSecondary, fontSize: 13);

    return FutureBuilder<int?>(
      future: upcoming,
      builder: (context, snapshot) {
        final ready = snapshot.connectionState == ConnectionState.done;
        final count = snapshot.data;

        return AlertDialog(
          backgroundColor: AppColors.bgCard,
          title: Text(
            AppStrings.deactivateTitle(staff.name),
            style: const TextStyle(color: AppColors.textPrimary),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  !ready
                      ? AppStrings.upcomingChecking
                      : count == null
                          ? AppStrings.upcomingUnknown
                          : AppStrings.upcomingCount(count),
                  style: style,
                ),
                const SizedBox(height: 8),
                const Text(AppStrings.noAutoCancel, style: style),
                if (takesBookings) ...[
                  const SizedBox(height: 8),
                  const Text(AppStrings.bookingHandover, style: style),
                ],
              ],
            ),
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
              onPressed:
                  ready ? () => Navigator.of(context).pop(true) : null,
              child: const Text(AppStrings.deactivate),
            ),
          ],
        );
      },
    );
  }
}
