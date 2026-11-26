import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/constants/app_colors.dart';

class BlockSlotDialog extends StatefulWidget {
  const BlockSlotDialog({super.key, required this.staffId});
  final String staffId;

  @override
  State<BlockSlotDialog> createState() => _BlockSlotDialogState();
}

class _BlockSlotDialogState extends State<BlockSlotDialog> {
  DateTime _selectedTime = DateTime.now().add(const Duration(minutes: 5));
  final _reasonController = TextEditingController(text: 'Manuel blok');

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final formatter = DateFormat('HH:mm');
    return AlertDialog(
      backgroundColor: AppColors.bgCard,
      title: const Row(
        children: [
          Icon(Icons.block, color: AppColors.statusCancelled),
          SizedBox(width: 8),
          Text('30dk Dolu İşaretle', style: TextStyle(color: AppColors.textPrimary)),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Başlangıç saatini seçin (30 dk boyunca bloke edilecek)',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 16),
          // Time chips (next 10 slots)
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: List.generate(10, (i) {
              final now = DateTime.now();
              final slotStart = DateTime(
                now.year, now.month, now.day,
                now.hour,
                (now.minute ~/ 30 + i) * 30 % 60,
              ).add(Duration(hours: (now.minute ~/ 30 + i) ~/ 2));
              final isSelected = _selectedTime == slotStart;
              return GestureDetector(
                onTap: () => setState(() => _selectedTime = slotStart),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: isSelected ? AppColors.primary : AppColors.bgCardLight,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    formatter.format(slotStart),
                    style: TextStyle(
                      color: isSelected ? Colors.black : AppColors.textPrimary,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _reasonController,
            decoration: const InputDecoration(
              labelText: 'Sebep',
              hintText: 'Mola, Özel randevu...',
            ),
            style: const TextStyle(color: AppColors.textPrimary),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('İptal', style: TextStyle(color: AppColors.textMuted)),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, {
            'staffId': widget.staffId,
            'startsAt': _selectedTime,
            'reason': _reasonController.text,
          }),
          child: const Text('Dolu İşaretle'),
        ),
      ],
    );
  }
}
