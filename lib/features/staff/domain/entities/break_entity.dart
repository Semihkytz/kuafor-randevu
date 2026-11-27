import 'package:equatable/equatable.dart';

/// Personel molası: ya haftalık ([dayOfWeek]) ya tek seferlik ([date]).
class BreakEntity extends Equatable {
  const BreakEntity({
    required this.id,
    required this.staffId,
    this.dayOfWeek,
    this.date,
    required this.startTime,
    required this.endTime,
    this.label,
  }) : assert((dayOfWeek == null) != (date == null));

  final String id;
  final String staffId;

  /// 1 = Pazartesi … 7 = Pazar (`DateTime.weekday` ile aynı).
  final int? dayOfWeek;

  /// Yalnızca gün; saat kısmı sıfır.
  final DateTime? date;

  final String startTime; // 'HH:mm'
  final String endTime; // 'HH:mm'
  final String? label;

  bool get isWeekly => dayOfWeek != null;

  /// Tek seferlik ve günü geçmiş.
  bool isPast(DateTime today) =>
      date != null &&
      date!.isBefore(DateTime(today.year, today.month, today.day));

  /// Haftalıklar önce (gün, saat), sonra tek seferlikler (tarih, saat).
  static int compare(BreakEntity a, BreakEntity b) {
    if (a.isWeekly != b.isWeekly) return a.isWeekly ? -1 : 1;
    final day = a.isWeekly
        ? a.dayOfWeek!.compareTo(b.dayOfWeek!)
        : a.date!.compareTo(b.date!);
    return day != 0 ? day : a.startTime.compareTo(b.startTime);
  }

  @override
  List<Object?> get props =>
      [id, staffId, dayOfWeek, date, startTime, endTime, label];
}
