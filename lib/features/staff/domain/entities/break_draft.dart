import 'package:equatable/equatable.dart';

/// Panelde girilen mola bilgileri. [dayOfWeek] ve [date]'ten yalnızca biri dolu.
class BreakDraft extends Equatable {
  const BreakDraft({
    this.dayOfWeek,
    this.date,
    required this.startTime,
    required this.endTime,
    required this.label,
  }) : assert((dayOfWeek == null) != (date == null));

  final int? dayOfWeek; // 1 = Pazartesi … 7 = Pazar
  final DateTime? date;
  final String startTime; // 'HH:mm'
  final String endTime; // 'HH:mm'
  final String label;

  @override
  List<Object?> get props => [dayOfWeek, date, startTime, endTime, label];
}
