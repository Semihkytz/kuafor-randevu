import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/clock_time.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/load_error.dart';
import '../../domain/entities/break_entity.dart';
import '../../domain/entities/staff_entity.dart';
import '../../domain/services/break_form_validator.dart';
import '../bloc/staff_detail_cubit.dart';
import '../widgets/break_form_dialog.dart';
import '../widgets/staff_form_dialog.dart';

/// Tek personel: bilgiler, mesai ve molalar. [StaffDetailCubit] üstten
/// sağlanır; üst çubuk ve menü panel kabuğundadır.
class StaffDetailScreen extends StatelessWidget {
  const StaffDetailScreen({super.key, this.now = DateTime.now});

  /// Testte "bugün"ü sabitlemek için.
  final DateTime Function() now;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<StaffDetailCubit, StaffDetailState>(
      listener: (context, state) {
        if (state is StaffDetailLoaded && state.message != null) {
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
          StaffDetailLoading() => const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
          StaffDetailError(:final message) => LoadError(
              message: message,
              onRetry: () => context.read<StaffDetailCubit>().load(),
            ),
          StaffDetailLoaded() => _Detail(state: state, today: now()),
        };
      },
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.state, required this.today});

  final StaffDetailLoaded state;
  final DateTime today;

  void _openStaffForm(BuildContext context) {
    final cubit = context.read<StaffDetailCubit>();
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => StaffFormDialog(
        staff: state.staff,
        onSave: cubit.updateStaff,
      ),
    );
  }

  void _openBreakForm(BuildContext context, [BreakEntity? existing]) {
    final cubit = context.read<StaffDetailCubit>();
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => BreakFormDialog(
        existing: existing,
        today: today,
        onSave: (draft) => existing == null
            ? cubit.createBreak(draft)
            : cubit.updateBreak(existing.id, draft),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, BreakEntity item) async {
    final cubit = context.read<StaffDetailCubit>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.bgCard,
        title: const Text(
          AppStrings.deleteBreakTitle,
          style: TextStyle(color: AppColors.textPrimary),
        ),
        content: Text(
          '${_when(item)} · ${item.startTime}–${item.endTime}',
          style: const TextStyle(color: AppColors.textSecondary),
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
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(AppStrings.delete),
          ),
        ],
      ),
    );
    if (confirmed == true && !cubit.isClosed) {
      await cubit.deleteBreak(item.id);
    }
  }

  static String _when(BreakEntity item) => item.isWeekly
      ? '${AppStrings.every} ${AppStrings.dayNames[item.dayOfWeek! - 1]}'
      : BreakFormValidator.formatDate(item.date!);

  @override
  Widget build(BuildContext context) {
    final staff = state.staff;
    final busy = state.busy;

    return Column(
      children: [
        SizedBox(
          height: 4,
          child: busy
              ? const LinearProgressIndicator(color: AppColors.primary)
              : null,
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 16),
            children: [
              _StaffCard(
                staff: staff,
                takesBookings: state.takesBookings,
                onEdit: busy ? null : () => _openStaffForm(context),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text(
                  AppStrings.breaks,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: ElevatedButton.icon(
                  onPressed: busy ? null : () => _openBreakForm(context),
                  icon: const Icon(Icons.add),
                  label: const Text(AppStrings.addBreak),
                ),
              ),
              if (state.breaks.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    AppStrings.noBreaks,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                ),
              for (final item in state.breaks)
                _BreakTile(
                  key: ValueKey(item.id),
                  title: _when(item),
                  item: item,
                  past: item.isPast(today),
                  onEdit: busy ? null : () => _openBreakForm(context, item),
                  onDelete:
                      busy ? null : () => _confirmDelete(context, item),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StaffCard extends StatelessWidget {
  const _StaffCard({
    required this.staff,
    required this.takesBookings,
    required this.onEdit,
  });

  final StaffEntity staff;
  final bool takesBookings;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(color: AppColors.textSecondary, fontSize: 13);

    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  staff.name,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                tooltip: AppStrings.editStaff,
                icon: const Icon(Icons.edit_outlined),
                onPressed: onEdit,
              ),
            ],
          ),
          Text(
            '${staff.role.label} · '
            '${staff.isActive ? AppStrings.active : AppStrings.inactive}',
            style: style,
          ),
          const SizedBox(height: 4),
          Text(
            '${AppStrings.workingHours}: '
            '${ClockTime.short(staff.workingStart)}–'
            '${ClockTime.short(staff.workingEnd)}',
            style: style,
          ),
          if (staff.phone != null) ...[
            const SizedBox(height: 4),
            Text(staff.phone!, style: style),
          ],
          if (staff.isActive) ...[
            const SizedBox(height: 4),
            Text(
              takesBookings
                  ? AppStrings.takesBookings
                  : AppStrings.takesNoBookings,
              style: style.copyWith(
                color: takesBookings ? AppColors.primary : AppColors.textMuted,
              ),
            ),
          ],
          const SizedBox(height: 8),
          const Text(
            AppStrings.accountNote,
            style: TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _BreakTile extends StatelessWidget {
  const _BreakTile({
    super.key,
    required this.title,
    required this.item,
    required this.past,
    required this.onEdit,
    required this.onDelete,
  });

  final String title;
  final BreakEntity item;
  final bool past;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final label = item.label;

    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  past ? '$title (${AppStrings.past})' : title,
                  style: TextStyle(
                    color:
                        past ? AppColors.textMuted : AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  [
                    '${item.startTime}–${item.endTime}',
                    if (label != null && label.isNotEmpty) label,
                  ].join(' · '),
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: AppStrings.editBreak,
            icon: const Icon(Icons.edit_outlined),
            onPressed: onEdit,
          ),
          IconButton(
            tooltip: AppStrings.delete,
            icon: const Icon(Icons.delete_outline),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}
