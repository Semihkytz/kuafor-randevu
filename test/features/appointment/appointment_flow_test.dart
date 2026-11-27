import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kuafor_app/core/constants/app_strings.dart';
import 'package:kuafor_app/core/errors/failures.dart';
import 'package:kuafor_app/features/appointment/data/datasources/appointment_datasource.dart';
import 'package:kuafor_app/features/appointment/presentation/bloc/appointment_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'booking_fakes.dart';

void main() {
  late FakeAppointments appointments;
  late FakeStaff staff;
  late AppointmentBloc bloc;

  setUp(() {
    appointments = FakeAppointments();
    staff = FakeStaff();
    bloc = buildBloc(appointments, staff, styleName: 'Low Fade');
  });

  tearDown(() => bloc.close());

  Future<void> send(AppointmentEvent event) async {
    bloc.add(event);
    await Future<void>.delayed(Duration.zero);
  }

  Future<void> toConfirm() async {
    await send(const ServiceSelected(service));
    await send(DateSelected(DateTime.utc(2030, 1, 7)));
    await send(SlotSelected(slot));
    await send(const CustomerInfoSubmitted(name: 'Ali', phone: '0555'));
  }

  AppointmentInProgress current() => bloc.state as AppointmentInProgress;

  test('geri her seferinde bir adım gider ve seçimleri korur', () async {
    await toConfirm();

    for (final step in [3, 2, 1, 0]) {
      await send(const StepBack());
      expect(current().step, step);
    }
    await send(const StepBack());

    expect(current().step, 0);
    expect(current().service, service);
    expect(current().slot, slot);
    expect(current().customerName, 'Ali');
  });

  test('listeden gelen gün takvimde seçili başlar, hizmet seçilince kalır',
      () async {
    final prefilled = buildBloc(
      appointments, staff,
      initialDate: DateTime(2030, 1, 8, 14, 30),
    );
    addTearDown(prefilled.close);

    final start = prefilled.state as AppointmentInProgress;
    expect(start.date, DateTime(2030, 1, 8));
    expect(start.step, 0);

    prefilled.add(const ServiceSelected(service));
    await Future<void>.delayed(Duration.zero);
    final chosen = prefilled.state as AppointmentInProgress;
    expect(chosen.step, 1);
    expect(chosen.date, DateTime(2030, 1, 8));
  });

  test('takvimin UTC günü salonun yerel gününe çevrilir', () async {
    await send(const ServiceSelected(service));
    await send(DateSelected(DateTime.utc(2030, 1, 7)));

    expect(current().date, DateTime(2030, 1, 7));
    expect(staff.requestedSalons, ['salon-1']);
  });

  test('başka hizmet seçilince eski saat silinir', () async {
    await toConfirm();
    await send(const StepBack());
    await send(const StepBack());
    await send(const StepBack());
    await send(const StepBack());
    await send(const ServiceSelected(service));

    expect(current().slot, isNull);
    expect(current().slots, isEmpty);
  });

  test('gönderirken onay adımında kalır; ikinci basış ve geri yok sayılır',
      () async {
    final gate = Completer<void>();
    appointments.createGate = gate.future;
    await toConfirm();

    await send(const AppointmentSubmitted());
    await send(const AppointmentSubmitted());
    await send(const StepBack());

    expect(current().step, 4);
    expect(current().isSubmitting, isTrue);
    expect(appointments.created, hasLength(1));

    gate.complete();
    await Future<void>.delayed(Duration.zero);
    expect(bloc.state, isA<AppointmentSuccess>());
  });

  test('seçilen model randevu notu olarak gönderilir', () async {
    await toConfirm();
    await send(const AppointmentSubmitted());

    expect(appointments.created.single.notes, 'İstenen model: Low Fade');
  });

  test('saat dolmuşsa güncel saatlerle saat adımına döner', () async {
    await toConfirm();
    appointments.createError = const SlotConflictFailure();

    await send(const AppointmentSubmitted());

    expect(current().step, 2);
    expect(current().slot, isNull);
    expect(current().isSubmitting, isFalse);
    expect(current().errorMessage, const SlotConflictFailure().message);
    expect(appointments.slotRequests, 2);
    expect(current().customerName, 'Ali');
  });

  test('başka hatada onay adımında kalır, ham hata göstermez', () async {
    await toConfirm();
    appointments.createError = Exception('socket kapandı');

    await send(const AppointmentSubmitted());

    expect(current().step, 4);
    expect(current().errorMessage, AppStrings.errorBooking);
    expect(current().slot, slot);

    appointments.createError = null;
    await send(const AppointmentSubmitted());
    expect(bloc.state, isA<AppointmentSuccess>());
  });

  test('saatler yüklenemezse tekrar denenebilir', () async {
    appointments.slotsError = Exception('ağ yok');
    await send(const ServiceSelected(service));
    await send(DateSelected(DateTime(2030, 1, 7)));

    expect(current().step, 2);
    expect(current().errorMessage, AppStrings.slotsFailed);

    appointments.slotsError = null;
    await send(DateSelected(current().date!));
    expect(current().errorMessage, isNull);
    expect(current().slots, [slot]);
  });

  group('book_appointment hataları', () {
    Failure map(String code, String message) =>
        SupabaseAppointmentDataSource.bookingFailure(
          PostgrestException(message: message, code: code),
        );

    test('çakışma ve dolu saat aynı hataya çevrilir', () {
      expect(map('23P01', 'exclusion'), const SlotConflictFailure());
      expect(
        map('P0001', 'Bu saat dolu, lütfen başka saat seçin'),
        const SlotConflictFailure(),
      );
      expect(map('P0001', 'Mesai saatleri dışında'),
          const SlotConflictFailure());
    });

    test('sunucunun diğer mesajları aynen, bilinmeyenler genel gösterilir', () {
      expect(map('P0001', 'Geçersiz telefon'),
          const ValidationFailure('Geçersiz telefon'));
      expect(map('42501', 'permission denied'),
          const ServerFailure(AppStrings.errorBooking));
    });
  });
}
