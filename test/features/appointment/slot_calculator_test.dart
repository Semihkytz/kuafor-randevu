import 'package:flutter_test/flutter_test.dart';
import 'package:kuafor_app/features/appointment/domain/entities/time_slot_entity.dart';
import 'package:kuafor_app/features/appointment/domain/services/slot_calculator.dart';
import 'package:kuafor_app/features/service/domain/entities/service_entity.dart';
import 'package:kuafor_app/features/staff/domain/entities/staff_entity.dart';

void main() {
  final calc = SlotCalculator();
  final date = DateTime(2030, 1, 7); // Pazartesi
  final dayBefore = DateTime(2030, 1, 6); // "şimdi" — tüm slotlar gelecekte

  DateTime at(int h, [int m = 0]) => DateTime(2030, 1, 7, h, m);

  const master = StaffEntity(
    id: 'm', name: 'Usta', role: StaffRole.master,
    workingStart: '09:00', workingEnd: '12:00',
  );
  const apprentice = StaffEntity(
    id: 'a', name: 'Çırak', role: StaffRole.apprentice,
    workingStart: '09:00', workingEnd: '12:00',
  );

  const haircut = ServiceEntity(
    id: 's1', name: 'Saç Kesimi', price: 300,
    durationMinutes: 30, assignedRole: ServiceRole.master,
  );
  const longService = ServiceEntity(
    id: 's2', name: 'Uzun', price: 500,
    durationMinutes: 60, assignedRole: ServiceRole.master,
  );
  const wash = ServiceEntity(
    id: 's3', name: 'Yıkama', price: 100,
    durationMinutes: 30, assignedRole: ServiceRole.apprentice,
  );
  const combo = ServiceEntity(
    id: 's4', name: 'Yıkama + Kesim', price: 400,
    durationMinutes: 60, assignedRole: ServiceRole.both,
    apprenticeDurationMinutes: 20,
  );

  List<DateTime> availableStarts(List<TimeSlotEntity> slots) =>
      slots.where((s) => s.isAvailable).map((s) => s.startTime).toList();

  group('SlotCalculator — usta hizmeti', () {
    test('boş günde mesai boyunca 30 dk aralıklarla slot üretir', () {
      final slots = calc.calculate(
        service: haircut, date: date, master: master,
        masterOccupied: const [], now: dayBefore,
      );
      expect(availableStarts(slots),
          [at(9), at(9, 30), at(10), at(10, 30), at(11), at(11, 30)]);
    });

    test('mesai bitişini aşan slotları listeden çıkarır', () {
      final slots = calc.calculate(
        service: longService, date: date, master: master,
        masterOccupied: const [], now: dayBefore,
      );
      expect(slots.last.startTime, at(11));
      expect(slots.last.endTime, at(12));
    });

    test('dolu aralıkla çakışan slotlar müsait değildir', () {
      final slots = calc.calculate(
        service: longService, date: date, master: master,
        masterOccupied: [OccupiedRange(start: at(10), end: at(10, 30))],
        now: dayBefore,
      );
      // 09:30-10:30 ve 10:00-11:00 çakışır; 09:00-10:00 ve 10:30-11:30 değil
      expect(availableStarts(slots), [at(9), at(10, 30), at(11)]);
    });

    test('bitişik aralıklar çakışma sayılmaz', () {
      final slots = calc.calculate(
        service: haircut, date: date, master: master,
        masterOccupied: [OccupiedRange(start: at(9, 30), end: at(10))],
        now: dayBefore,
      );
      expect(availableStarts(slots), containsAll([at(9), at(10)]));
      expect(availableStarts(slots), isNot(contains(at(9, 30))));
    });

    test('molalar dolu sayılır', () {
      final slots = calc.calculate(
        service: haircut, date: date, master: master,
        masterOccupied: const [],
        masterBreaks: [OccupiedRange(start: at(11), end: at(12))],
        now: dayBefore,
      );
      expect(availableStarts(slots), [at(9), at(9, 30), at(10), at(10, 30)]);
    });

    test('geçmişte kalan slotlar müsait değildir', () {
      final slots = calc.calculate(
        service: haircut, date: date, master: master,
        masterOccupied: const [], now: at(10, 15),
      );
      expect(availableStarts(slots), [at(10, 30), at(11), at(11, 30)]);
    });
  });

  group('SlotCalculator — çırak hizmeti', () {
    test('çırak yoksa slot üretmez', () {
      final slots = calc.calculate(
        service: wash, date: date, master: master,
        masterOccupied: const [], now: dayBefore,
      );
      expect(slots, isEmpty);
    });

    test('ustanın doluluğu çırak hizmetini etkilemez', () {
      final slots = calc.calculate(
        service: wash, date: date, master: master, apprentice: apprentice,
        masterOccupied: [OccupiedRange(start: at(9), end: at(12))],
        apprenticeOccupied: [OccupiedRange(start: at(9), end: at(9, 30))],
        now: dayBefore,
      );
      expect(availableStarts(slots).first, at(9, 30));
      expect(availableStarts(slots), hasLength(5));
    });
  });

  group('SlotCalculator — birleşik (usta + çırak) hizmet', () {
    test('usta penceresi çırak bitince başlar', () {
      final slots = calc.calculate(
        service: combo, date: date, master: master, apprentice: apprentice,
        masterOccupied: const [], now: dayBefore,
      );
      final first = slots.first;
      expect(first.startTime, at(9));
      expect(first.masterStartTime, at(9, 20));
      expect(first.endTime, at(10));
    });

    test('çırak penceresi doluysa slot müsait değildir', () {
      final slots = calc.calculate(
        service: combo, date: date, master: master, apprentice: apprentice,
        masterOccupied: const [],
        apprenticeOccupied: [OccupiedRange(start: at(9, 10), end: at(9, 15))],
        now: dayBefore,
      );
      expect(slots.first.isAvailable, isFalse);
    });

    test('usta sadece çırak penceresinde doluysa slot müsaittir', () {
      // Birleşik hizmette usta 09:20'de devralır; 09:00-09:20 meşguliyeti sorun değil
      final slots = calc.calculate(
        service: combo, date: date, master: master, apprentice: apprentice,
        masterOccupied: [OccupiedRange(start: at(9), end: at(9, 20))],
        now: dayBefore,
      );
      expect(slots.first.isAvailable, isTrue);
    });

    test('usta penceresi doluysa slot müsait değildir', () {
      final slots = calc.calculate(
        service: combo, date: date, master: master, apprentice: apprentice,
        masterOccupied: [OccupiedRange(start: at(9, 40), end: at(9, 50))],
        now: dayBefore,
      );
      expect(slots.first.isAvailable, isFalse);
    });
  });

  group('SlotCalculator — farklı mesailer', () {
    StaffEntity staff(StaffRole role, String start, String end) => StaffEntity(
          id: role.name, name: role.name, role: role,
          workingStart: start, workingEnd: end,
        );

    List<DateTime> starts(
      ServiceEntity service, {
      required StaffEntity master,
      required StaffEntity apprentice,
    }) =>
        calc
            .calculate(
              service: service, date: date,
              master: master, apprentice: apprentice,
              masterOccupied: const [], now: dayBefore,
            )
            .map((s) => s.startTime)
            .toList();

    test('çırak hizmeti ustadan erken başlayan çırağın saatini gösterir', () {
      final result = starts(
        wash,
        master: staff(StaffRole.master, '11:00', '12:00'),
        apprentice: staff(StaffRole.apprentice, '09:00', '10:00'),
      );
      expect(result, [at(9), at(9, 30)]);
    });

    test('çırak hizmeti ustadan geç biten çırağın saatini kesmez', () {
      final result = starts(
        wash,
        master: staff(StaffRole.master, '09:00', '10:00'),
        apprentice: staff(StaffRole.apprentice, '11:00', '12:00'),
      );
      expect(result, [at(11), at(11, 30)]);
    });

    test('usta hizmeti çırağın mesaisinden etkilenmez', () {
      final result = starts(
        haircut,
        master: staff(StaffRole.master, '10:00', '11:00'),
        apprentice: staff(StaffRole.apprentice, '09:00', '20:00'),
      );
      expect(result, [at(10), at(10, 30)]);
    });

    test('birleşik hizmet çırak gelmeden başlamaz', () {
      final result = starts(
        combo,
        master: staff(StaffRole.master, '09:00', '12:00'),
        apprentice: staff(StaffRole.apprentice, '10:00', '12:00'),
      );
      expect(result, [at(10), at(10, 30), at(11)]);
    });

    test('birleşik hizmette usta dilimi usta mesaisine sığmalı', () {
      // Çırak 20 dk, usta 40 dk. 09:30'da usta 09:50'de devralır: erken.
      final result = starts(
        combo,
        master: staff(StaffRole.master, '10:00', '11:30'),
        apprentice: staff(StaffRole.apprentice, '09:00', '20:00'),
      );
      expect(result, [at(10), at(10, 30)]);
    });

    test('usta, çırak dilimi biterken işe başlayabilir', () {
      final result = starts(
        combo,
        master: staff(StaffRole.master, '09:20', '10:00'),
        apprentice: staff(StaffRole.apprentice, '09:00', '12:00'),
      );
      expect(result, [at(9)]);
    });

    test('birleşik hizmette çırak dilimi çırak mesaisine sığmalı', () {
      final result = starts(
        combo,
        master: staff(StaffRole.master, '09:00', '20:00'),
        apprentice: staff(StaffRole.apprentice, '09:00', '09:45'),
      );
      // 09:30 başlangıcında çırak 09:50'ye kalır.
      expect(result, [at(9)]);
    });

    test('veritabanından gelen saniyeli saat okunur', () {
      final result = starts(
        haircut,
        master: staff(StaffRole.master, '09:00:00', '10:00:00'),
        apprentice: apprentice,
      );
      expect(result, [at(9), at(9, 30)]);
    });
  });
}
