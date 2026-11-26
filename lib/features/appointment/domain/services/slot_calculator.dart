
import '../entities/time_slot_entity.dart';
import '../../../service/domain/entities/service_entity.dart';
import '../../../staff/domain/entities/staff_entity.dart';

/// Represents an already-occupied time range for a given staff member.
class OccupiedRange {
  const OccupiedRange({required this.start, required this.end});
  final DateTime start;
  final DateTime end;
}

/// SlotCalculator — Pure Dart service, no external dependencies.
///
/// Produces a list of 30-minute candidate slots for the given [date],
/// then filters out any that overlap with [masterOccupied], [apprenticeOccupied]
/// or [breaks]. For 'both' services, validates that both the apprentice
/// and master windows are free before marking a slot as available.
class SlotCalculator {
  static const int _slotIntervalMinutes = 30;

  /// Main entry point.
  ///
  /// [service]            — the service to be booked
  /// [date]               — the calendar date to compute slots for
  /// [master]             — the master staff member
  /// [masterOccupied]     — already-occupied ranges for the master
  /// [apprentice]         — the apprentice staff member (required for 'both')
  /// [apprenticeOccupied] — already-occupied ranges for the apprentice
  /// [masterBreaks]       — break ranges for the master
  /// [apprenticeBreaks]   — break ranges for the apprentice
  /// [now]                — current time; slots starting before it are
  ///                        marked unavailable (defaults to DateTime.now())
  List<TimeSlotEntity> calculate({
    required ServiceEntity service,
    required DateTime date,
    required StaffEntity master,
    required List<OccupiedRange> masterOccupied,
    StaffEntity? apprentice,
    List<OccupiedRange> apprenticeOccupied = const [],
    List<OccupiedRange> masterBreaks = const [],
    List<OccupiedRange> apprenticeBreaks = const [],
    DateTime? now,
  }) {
    final currentTime = now ?? DateTime.now();
    final workStart = _parseTime(date, master.workingStart);
    final workEnd = _parseTime(date, master.workingEnd);

    // All occupied ranges combined per staff
    final masterBlocked = [...masterOccupied, ...masterBreaks];
    final apprenticeBlocked = [...apprenticeOccupied, ...apprenticeBreaks];

    final candidates = _generateCandidates(workStart, workEnd);
    final slots = <TimeSlotEntity>[];

    for (final candidateStart in candidates) {
      switch (service.assignedRole) {
        case ServiceRole.master:
          slots.add(_checkMasterSlot(
            candidateStart,
            service.durationMinutes,
            masterBlocked,
            workEnd,
          ));

        case ServiceRole.apprentice:
          if (apprentice == null) continue;
          final apprenticeWorkEnd = _parseTime(date, apprentice.workingEnd);
          slots.add(_checkApprenticeSlot(
            candidateStart,
            service.durationMinutes,
            apprenticeBlocked,
            apprenticeWorkEnd,
          ));

        case ServiceRole.both:
          if (apprentice == null) continue;
          final apprenticeWorkEnd = _parseTime(date, apprentice.workingEnd);
          slots.add(_checkBothSlot(
            candidateStart: candidateStart,
            apprenticeDuration: service.apprenticeDurationMinutes!,
            masterDuration: service.masterDurationMinutes,
            masterBlocked: masterBlocked,
            apprenticeBlocked: apprenticeBlocked,
            masterWorkEnd: workEnd,
            apprenticeWorkEnd: apprenticeWorkEnd,
          ));
      }
    }

    // Remove slots that run past working hours; mark past slots unavailable
    return slots
        .where((s) => !s.endTime.isAfter(workEnd))
        .map((s) => s.startTime.isBefore(currentTime) && s.isAvailable
            ? s.copyWith(status: SlotStatus.unavailable)
            : s)
        .toList();
  }

  // ── Private helpers ────────────────────────────────────────────────

  List<DateTime> _generateCandidates(
    DateTime workStart,
    DateTime workEnd,
  ) {
    final candidates = <DateTime>[];
    var current = workStart;
    while (current.isBefore(workEnd)) {
      candidates.add(current);
      current = current.add(const Duration(minutes: _slotIntervalMinutes));
    }
    return candidates;
  }

  TimeSlotEntity _checkMasterSlot(
    DateTime start,
    int durationMinutes,
    List<OccupiedRange> masterBlocked,
    DateTime workEnd,
  ) {
    final end = start.add(Duration(minutes: durationMinutes));
    if (end.isAfter(workEnd)) {
      return TimeSlotEntity(
        startTime: start, endTime: end, status: SlotStatus.unavailable,
      );
    }
    final available = !_overlaps(start, end, masterBlocked);
    return TimeSlotEntity(
      startTime: start,
      endTime: end,
      status: available ? SlotStatus.available : SlotStatus.unavailable,
    );
  }

  TimeSlotEntity _checkApprenticeSlot(
    DateTime start,
    int durationMinutes,
    List<OccupiedRange> apprenticeBlocked,
    DateTime apprenticeWorkEnd,
  ) {
    final end = start.add(Duration(minutes: durationMinutes));
    if (end.isAfter(apprenticeWorkEnd)) {
      return TimeSlotEntity(
        startTime: start, endTime: end, status: SlotStatus.unavailable,
      );
    }
    final available = !_overlaps(start, end, apprenticeBlocked);
    return TimeSlotEntity(
      startTime: start,
      endTime: end,
      status: available ? SlotStatus.available : SlotStatus.unavailable,
    );
  }

  TimeSlotEntity _checkBothSlot({
    required DateTime candidateStart,
    required int apprenticeDuration,
    required int masterDuration,
    required List<OccupiedRange> masterBlocked,
    required List<OccupiedRange> apprenticeBlocked,
    required DateTime masterWorkEnd,
    required DateTime apprenticeWorkEnd,
  }) {
    // Apprentice window: [candidateStart, candidateStart + apprenticeDuration)
    final apprenticeEnd =
        candidateStart.add(Duration(minutes: apprenticeDuration));

    // Master window starts immediately after apprentice finishes
    final masterStart = apprenticeEnd;
    final masterEnd = masterStart.add(Duration(minutes: masterDuration));
    final totalEnd = masterEnd;

    // Bounds check
    if (apprenticeEnd.isAfter(apprenticeWorkEnd) ||
        masterEnd.isAfter(masterWorkEnd)) {
      return TimeSlotEntity(
        startTime: candidateStart,
        endTime: totalEnd,
        status: SlotStatus.unavailable,
      );
    }

    // Conflict checks
    final apprenticeConflict =
        _overlaps(candidateStart, apprenticeEnd, apprenticeBlocked);
    final masterConflict = _overlaps(masterStart, masterEnd, masterBlocked);

    final available = !apprenticeConflict && !masterConflict;

    return TimeSlotEntity(
      startTime: candidateStart,
      endTime: totalEnd,
      status: available ? SlotStatus.available : SlotStatus.unavailable,
      masterStartTime: masterStart,
    );
  }

  /// Returns true if [start, end) overlaps with any range in [occupied].
  bool _overlaps(
    DateTime start,
    DateTime end,
    List<OccupiedRange> occupied,
  ) {
    for (final range in occupied) {
      // Overlap condition: start < range.end AND end > range.start
      if (start.isBefore(range.end) && end.isAfter(range.start)) {
        return true;
      }
    }
    return false;
  }

  DateTime _parseTime(DateTime date, String timeStr) {
    // timeStr format: 'HH:mm' or 'HH:mm:ss'
    final parts = timeStr.split(':');
    final hour = int.parse(parts[0]);
    final minute = int.parse(parts[1]);
    return DateTime(date.year, date.month, date.day, hour, minute);
  }
}
