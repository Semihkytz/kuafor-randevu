
import '../entities/time_slot_entity.dart';
import '../../../service/domain/entities/service_entity.dart';
import '../../../staff/domain/entities/staff_entity.dart';

/// Represents an already-occupied time range for a given staff member.
class OccupiedRange {
  const OccupiedRange({required this.start, required this.end});
  final DateTime start;
  final DateTime end;
}

/// One staff member's working hours on a given date.
typedef _Hours = ({DateTime start, DateTime end});

/// SlotCalculator — Pure Dart service, no external dependencies.
///
/// Produces 30-minute candidate slots for the given [date], starting at the
/// working start of whoever works first (the apprentice for 'both' services).
/// A candidate is listed only if every part of the service fits inside the
/// working hours of the person doing it; listed slots are unavailable if they
/// overlap an occupied range or a break.
class SlotCalculator {
  static const int _slotIntervalMinutes = 30;

  /// Main entry point.
  ///
  /// [service]            — the service to be booked
  /// [date]               — the calendar date to compute slots for
  /// [master]             — the master staff member
  /// [masterOccupied]     — already-occupied ranges for the master
  /// [apprentice]         — the apprentice (required for apprentice and 'both')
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
    final masterHours = _workingHours(date, master);
    final apprenticeHours =
        apprentice == null ? null : _workingHours(date, apprentice);

    // All occupied ranges combined per staff
    final masterBlocked = [...masterOccupied, ...masterBreaks];
    final apprenticeBlocked = [...apprenticeOccupied, ...apprenticeBreaks];

    final List<TimeSlotEntity> slots;
    switch (service.assignedRole) {
      case ServiceRole.master:
        slots = _singleStaffSlots(
          service.durationMinutes, masterHours, masterBlocked,
        );

      case ServiceRole.apprentice:
        if (apprenticeHours == null) return [];
        slots = _singleStaffSlots(
          service.durationMinutes, apprenticeHours, apprenticeBlocked,
        );

      case ServiceRole.both:
        if (apprenticeHours == null) return [];
        slots = _combinedSlots(
          apprenticeDuration: service.apprenticeDurationMinutes!,
          masterDuration: service.masterDurationMinutes,
          masterHours: masterHours,
          apprenticeHours: apprenticeHours,
          masterBlocked: masterBlocked,
          apprenticeBlocked: apprenticeBlocked,
        );
    }

    // Mark past slots unavailable
    return slots
        .map((s) => s.startTime.isBefore(currentTime) && s.isAvailable
            ? s.copyWith(status: SlotStatus.unavailable)
            : s)
        .toList();
  }

  // ── Private helpers ────────────────────────────────────────────────

  List<TimeSlotEntity> _singleStaffSlots(
    int durationMinutes,
    _Hours hours,
    List<OccupiedRange> blocked,
  ) {
    final slots = <TimeSlotEntity>[];
    for (final start in _generateCandidates(hours)) {
      final end = start.add(Duration(minutes: durationMinutes));
      if (end.isAfter(hours.end)) continue;

      slots.add(TimeSlotEntity(
        startTime: start,
        endTime: end,
        status: _status(!_overlaps(start, end, blocked)),
      ));
    }
    return slots;
  }

  List<TimeSlotEntity> _combinedSlots({
    required int apprenticeDuration,
    required int masterDuration,
    required _Hours masterHours,
    required _Hours apprenticeHours,
    required List<OccupiedRange> masterBlocked,
    required List<OccupiedRange> apprenticeBlocked,
  }) {
    final slots = <TimeSlotEntity>[];
    for (final start in _generateCandidates(apprenticeHours)) {
      // Apprentice window: [start, start + apprenticeDuration)
      final apprenticeEnd = start.add(Duration(minutes: apprenticeDuration));

      // Master window starts immediately after apprentice finishes
      final masterStart = apprenticeEnd;
      final masterEnd = masterStart.add(Duration(minutes: masterDuration));

      if (apprenticeEnd.isAfter(apprenticeHours.end) ||
          masterStart.isBefore(masterHours.start) ||
          masterEnd.isAfter(masterHours.end)) {
        continue;
      }

      final available = !_overlaps(start, apprenticeEnd, apprenticeBlocked) &&
          !_overlaps(masterStart, masterEnd, masterBlocked);

      slots.add(TimeSlotEntity(
        startTime: start,
        endTime: masterEnd,
        status: _status(available),
        masterStartTime: masterStart,
      ));
    }
    return slots;
  }

  List<DateTime> _generateCandidates(_Hours hours) {
    final candidates = <DateTime>[];
    var current = hours.start;
    while (current.isBefore(hours.end)) {
      candidates.add(current);
      current = current.add(const Duration(minutes: _slotIntervalMinutes));
    }
    return candidates;
  }

  SlotStatus _status(bool available) =>
      available ? SlotStatus.available : SlotStatus.unavailable;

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

  _Hours _workingHours(DateTime date, StaffEntity staff) => (
        start: _parseTime(date, staff.workingStart),
        end: _parseTime(date, staff.workingEnd),
      );

  DateTime _parseTime(DateTime date, String timeStr) {
    // timeStr format: 'HH:mm' or 'HH:mm:ss'
    final parts = timeStr.split(':');
    final hour = int.parse(parts[0]);
    final minute = int.parse(parts[1]);
    return DateTime(date.year, date.month, date.day, hour, minute);
  }
}
