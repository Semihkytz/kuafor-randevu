import 'package:equatable/equatable.dart';

enum SlotStatus { available, unavailable, selected }

class TimeSlotEntity extends Equatable {
  const TimeSlotEntity({
    required this.startTime,
    required this.endTime,
    required this.status,
    this.masterStartTime,
  });

  final DateTime startTime;
  final DateTime endTime;
  final SlotStatus status;

  /// For 'both' services, when the master segment starts (after apprentice)
  final DateTime? masterStartTime;

  bool get isAvailable => status == SlotStatus.available;
  bool get isSelected => status == SlotStatus.selected;

  TimeSlotEntity copyWith({SlotStatus? status}) {
    return TimeSlotEntity(
      startTime: startTime,
      endTime: endTime,
      status: status ?? this.status,
      masterStartTime: masterStartTime,
    );
  }

  @override
  List<Object?> get props => [startTime, endTime, status, masterStartTime];
}
