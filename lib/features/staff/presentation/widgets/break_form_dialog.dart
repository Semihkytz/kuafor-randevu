import 'package:flutter/material.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/clock_time.dart';
import '../../../../shared/widgets/form_dialog.dart';
import '../../domain/entities/break_draft.dart';
import '../../domain/entities/break_entity.dart';
import '../../domain/services/break_form_validator.dart';
import '../../domain/services/staff_form_validator.dart';

/// Mola ekleme / düzenleme penceresi.
class BreakFormDialog extends StatefulWidget {
  const BreakFormDialog({
    super.key,
    this.existing,
    required this.today,
    required this.onSave,
  });

  /// `null` ise yeni mola.
  final BreakEntity? existing;

  final DateTime today;

  /// Başarılıysa `null` döner ve pencere kapanır; değilse mesaj gösterilir.
  final Future<String?> Function(BreakDraft draft) onSave;

  @override
  State<BreakFormDialog> createState() => _BreakFormDialogState();
}

class _BreakFormDialogState extends State<BreakFormDialog> {
  late bool _weekly = widget.existing?.isWeekly ?? true;
  late int _day = widget.existing?.dayOfWeek ?? widget.today.weekday;
  late final _date = TextEditingController(
    text: BreakFormValidator.formatDate(
      widget.existing?.date ?? widget.today,
    ),
  );
  late final _start = TextEditingController(text: widget.existing?.startTime);
  late final _end = TextEditingController(text: widget.existing?.endTime);
  late final _label = TextEditingController(
    text: widget.existing == null
        ? AppStrings.defaultBreakLabel
        : widget.existing!.label,
  );

  @override
  void dispose() {
    _date.dispose();
    _start.dispose();
    _end.dispose();
    _label.dispose();
    super.dispose();
  }

  Future<String?> _save() {
    final label = _label.text.trim();
    return widget.onSave(
      BreakDraft(
        dayOfWeek: _weekly ? _day : null,
        date: _weekly ? null : BreakFormValidator.parseDate(_date.text),
        startTime: ClockTime.normalize(_start.text),
        endTime: ClockTime.normalize(_end.text),
        label: label.isEmpty ? AppStrings.defaultBreakLabel : label,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FormDialog(
      title: widget.existing == null
          ? AppStrings.addBreak
          : AppStrings.editBreak,
      onSave: _save,
      children: [
        ChoiceRow<bool>(
          values: const [true, false],
          selected: _weekly,
          label: (weekly) => weekly ? AppStrings.weekly : AppStrings.oneTime,
          onSelected: (weekly) => setState(() => _weekly = weekly),
        ),
        const SizedBox(height: 12),
        if (_weekly)
          ChoiceRow<int>(
            values: const [1, 2, 3, 4, 5, 6, 7],
            selected: _day,
            label: (day) => AppStrings.shortDayNames[day - 1],
            onSelected: (day) => setState(() => _day = day),
          )
        else
          TextFormField(
            key: const Key('break-date'),
            controller: _date,
            keyboardType: TextInputType.datetime,
            decoration: const InputDecoration(
              labelText: AppStrings.breakDate,
              hintText: AppStrings.dateHint,
            ),
            validator: (value) => BreakFormValidator.date(
              value,
              today: widget.today,
              original: widget.existing?.date,
            ),
          ),
        const SizedBox(height: 12),
        TextFormField(
          key: const Key('break-start'),
          controller: _start,
          keyboardType: TextInputType.datetime,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: AppStrings.breakStart,
            hintText: AppStrings.timeHint,
          ),
          validator: StaffFormValidator.startTime,
        ),
        const SizedBox(height: 12),
        TextFormField(
          key: const Key('break-end'),
          controller: _end,
          keyboardType: TextInputType.datetime,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: AppStrings.breakEnd,
            hintText: AppStrings.timeHint,
            helperText: AppStrings.dayOffNote,
            helperMaxLines: 3,
          ),
          validator: (value) => StaffFormValidator.endTime(
            value,
            startInput: _start.text,
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          key: const Key('break-label'),
          controller: _label,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: AppStrings.breakLabel),
        ),
      ],
    );
  }
}
