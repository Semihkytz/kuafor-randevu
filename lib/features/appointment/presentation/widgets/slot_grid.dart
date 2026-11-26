import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/constants/app_colors.dart';
import '../../domain/entities/time_slot_entity.dart';

class SlotGrid extends StatelessWidget {
  const SlotGrid({
    super.key,
    required this.slots,
    required this.selected,
    required this.onSlotSelected,
  });

  final List<TimeSlotEntity> slots;
  final TimeSlotEntity? selected;
  final void Function(TimeSlotEntity) onSlotSelected;

  @override
  Widget build(BuildContext context) {
    if (slots.isEmpty) {
      return const Center(
        child: Text(
          'Bu tarih için uygun saat yok.',
          style: TextStyle(color: AppColors.textMuted),
        ),
      );
    }

    final formatter = DateFormat('HH:mm');
    final availableSlots = slots.where((s) => s.isAvailable).toList();
    final unavailableSlots = slots.where((s) => !s.isAvailable).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${availableSlots.length} uygun saat',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ...availableSlots.map((slot) => _SlotChip(
                label: formatter.format(slot.startTime),
                isSelected: selected?.startTime == slot.startTime,
                status: SlotStatus.available,
                onTap: () => onSlotSelected(slot),
              )),
              ...unavailableSlots.map((slot) => _SlotChip(
                label: formatter.format(slot.startTime),
                isSelected: false,
                status: SlotStatus.unavailable,
                onTap: null,
              )),
            ],
          ),
          const SizedBox(height: 24),
          // Legend
          Row(
            children: [
              _LegendDot(color: AppColors.slotAvailable, label: 'Uygun'),
              const SizedBox(width: 16),
              _LegendDot(color: AppColors.slotUnavailable, label: 'Dolu'),
              const SizedBox(width: 16),
              _LegendDot(color: AppColors.primary, label: 'Seçili'),
            ],
          ),
        ],
      ),
    );
  }
}

class _SlotChip extends StatelessWidget {
  const _SlotChip({
    required this.label,
    required this.isSelected,
    required this.status,
    this.onTap,
  });

  final String label;
  final bool isSelected;
  final SlotStatus status;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    Color bgColor;
    Color textColor;
    Color borderColor;

    if (isSelected) {
      bgColor = AppColors.primary;
      textColor = Colors.black;
      borderColor = AppColors.primary;
    } else if (status == SlotStatus.available) {
      bgColor = AppColors.slotAvailable;
      textColor = AppColors.textPrimary;
      borderColor = AppColors.statusCompleted.withValues(alpha: 0.4);
    } else {
      bgColor = AppColors.slotUnavailable;
      textColor = AppColors.textMuted;
      borderColor = AppColors.slotUnavailable;
    }

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 72,
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: borderColor),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: textColor,
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(color: AppColors.textMuted, fontSize: 11)),
      ],
    );
  }
}
