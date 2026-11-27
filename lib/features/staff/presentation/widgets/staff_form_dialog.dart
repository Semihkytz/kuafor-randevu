import 'package:flutter/material.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/clock_time.dart';
import '../../../../shared/widgets/form_dialog.dart';
import '../../domain/entities/staff_draft.dart';
import '../../domain/entities/staff_entity.dart';
import '../../domain/services/staff_form_validator.dart';

/// Personel ekleme / düzenleme penceresi.
class StaffFormDialog extends StatefulWidget {
  const StaffFormDialog({super.key, this.staff, required this.onSave});

  /// `null` ise yeni personel.
  final StaffEntity? staff;

  /// Başarılıysa `null` döner ve pencere kapanır; değilse mesaj gösterilir.
  final Future<String?> Function(StaffDraft draft) onSave;

  @override
  State<StaffFormDialog> createState() => _StaffFormDialogState();
}

class _StaffFormDialogState extends State<StaffFormDialog> {
  late final _name = TextEditingController(text: widget.staff?.name);
  late final _phone = TextEditingController(text: widget.staff?.phone);
  late final _start = TextEditingController(
    text: ClockTime.short(widget.staff?.workingStart ?? '09:00'),
  );
  late final _end = TextEditingController(
    text: ClockTime.short(widget.staff?.workingEnd ?? '20:00'),
  );
  late StaffRole _role = widget.staff?.role ?? StaffRole.master;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _start.dispose();
    _end.dispose();
    super.dispose();
  }

  Future<String?> _save() {
    final phone = _phone.text.trim();
    return widget.onSave(
      StaffDraft(
        name: _name.text.trim(),
        role: _role,
        phone: phone.isEmpty ? null : phone,
        workingStart: ClockTime.normalize(_start.text),
        workingEnd: ClockTime.normalize(_end.text),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FormDialog(
      title: widget.staff == null
          ? AppStrings.addStaff
          : AppStrings.editStaff,
      onSave: _save,
      children: [
        TextFormField(
          key: const Key('staff-name'),
          controller: _name,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(labelText: AppStrings.name),
          validator: StaffFormValidator.name,
        ),
        const SizedBox(height: 12),
        ChoiceRow<StaffRole>(
          values: StaffRole.values,
          selected: _role,
          label: (role) => role.label,
          onSelected: (role) => setState(() => _role = role),
        ),
        const SizedBox(height: 12),
        TextFormField(
          key: const Key('staff-phone'),
          controller: _phone,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(labelText: AppStrings.phone),
          validator: StaffFormValidator.phone,
        ),
        const SizedBox(height: 12),
        TextFormField(
          key: const Key('staff-start'),
          controller: _start,
          keyboardType: TextInputType.datetime,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: AppStrings.workingStart,
            hintText: AppStrings.timeHint,
          ),
          validator: StaffFormValidator.startTime,
        ),
        const SizedBox(height: 12),
        TextFormField(
          key: const Key('staff-end'),
          controller: _end,
          keyboardType: TextInputType.datetime,
          decoration: const InputDecoration(
            labelText: AppStrings.workingEnd,
            hintText: AppStrings.timeHint,
            helperText: AppStrings.scheduleChangeNote,
            helperMaxLines: 3,
          ),
          validator: (value) => StaffFormValidator.endTime(
            value,
            startInput: _start.text,
          ),
        ),
      ],
    );
  }
}
