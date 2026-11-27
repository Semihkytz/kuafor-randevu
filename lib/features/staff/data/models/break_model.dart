import '../../../../core/utils/clock_time.dart';
import '../../domain/entities/break_draft.dart';
import '../../domain/entities/break_entity.dart';

class BreakModel extends BreakEntity {
  const BreakModel({
    required super.id,
    required super.staffId,
    super.dayOfWeek,
    super.date,
    required super.startTime,
    required super.endTime,
    super.label,
  });

  factory BreakModel.fromJson(Map<String, dynamic> json) {
    final date = json['break_date'] as String?;
    return BreakModel(
      id: json['id'] as String,
      staffId: json['staff_id'] as String,
      dayOfWeek: json['day_of_week'] as int?,
      date: date == null ? null : DateTime.parse(date),
      startTime: ClockTime.short(json['start_time'] as String),
      endTime: ClockTime.short(json['end_time'] as String),
      label: json['label'] as String?,
    );
  }

  /// İki tür alanı da her zaman gönderilir: tür değişince eskisi boşalmalı
  /// (`break_type_valid` kısıtı).
  static Map<String, dynamic> draftToJson(BreakDraft draft) => {
        'day_of_week': draft.dayOfWeek,
        'break_date': draft.date == null ? null : _isoDate(draft.date!),
        'start_time': draft.startTime,
        'end_time': draft.endTime,
        'label': draft.label,
      };

  /// Takvim günü; saat dilimine çevrilmez.
  static String _isoDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
