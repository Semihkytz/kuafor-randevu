import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuafor_app/core/constants/app_strings.dart';
import 'package:kuafor_app/core/theme/app_theme.dart';
import 'package:kuafor_app/core/utils/locale_setup.dart';
import 'package:kuafor_app/features/appointment/presentation/screens/booking_screen.dart';
import 'package:kuafor_app/features/service/domain/usecases/get_services.dart';
import 'package:kuafor_app/features/service/presentation/bloc/service_list_cubit.dart';
import 'package:table_calendar/table_calendar.dart';

import 'booking_fakes.dart';

void main() {
  setUpAll(initLocales);

  late FakeAppointments appointments;
  late FakeServices services;
  late int exits;

  setUp(() {
    appointments = FakeAppointments();
    services = FakeServices();
    exits = 0;
  });

  Future<void> pumpBooking(WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: MultiBlocProvider(
        providers: [
          BlocProvider(
              create: (_) => buildBloc(appointments, FakeStaff())),
          BlocProvider(
            create: (_) =>
                ServiceListCubit(GetServices(services), 'salon-1')..load(),
          ),
        ],
        child: BookingView(onExit: () => exits++, onDone: () {}),
      ),
    ));
    await tester.pumpAndSettle();
  }

  /// Yarını seçer; ayın son günüyse takvimde sonraki aya geçmek gerekmez,
  /// çünkü bugün de seçilebilir.
  Future<void> pickToday(WidgetTester tester) async {
    final calendar =
        tester.widget<TableCalendar<dynamic>>(find.byType(TableCalendar));
    final now = DateTime.now();
    calendar.onDaySelected!(DateTime.utc(now.year, now.month, now.day), now);
    await tester.pumpAndSettle();
  }

  Future<void> toCustomerInfo(WidgetTester tester) async {
    await tester.tap(find.text(service.name));
    await tester.pumpAndSettle();
    await pickToday(tester);
    await tester.tap(find.text('10:00'));
    await tester.pumpAndSettle();
  }

  Future<void> toConfirm(WidgetTester tester) async {
    await toCustomerInfo(tester);
    await tester.enterText(find.byType(TextFormField).first, 'Ali');
    await tester.enterText(find.byType(TextFormField).at(1), '0532 111 22 33');
    await tester.tap(find.text(AppStrings.proceed));
    await tester.pumpAndSettle();
  }

  testWidgets('cep telefonu olmadan ilerlenmez; özet okunur numara gösterir',
      (tester) async {
    await pumpBooking(tester);
    await toCustomerInfo(tester);
    await tester.enterText(find.byType(TextFormField).first, 'Ali');
    await tester.enterText(find.byType(TextFormField).at(1), '0212 555 11 22');

    await tester.tap(find.text(AppStrings.proceed));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.phoneInvalid), findsOneWidget);
    expect(find.text(AppStrings.proceed), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(1), '+905321112233');
    await tester.tap(find.text(AppStrings.proceed));
    await tester.pumpAndSettle();
    expect(find.text('0532 111 22 33'), findsOneWidget);
  });

  testWidgets('ilk adımda geri salon sayfasına döner', (tester) async {
    await pumpBooking(tester);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(exits, 1);
  });

  testWidgets('geri bir önceki adıma döner, seçimler kaybolmaz',
      (tester) async {
    await pumpBooking(tester);
    await toConfirm(tester);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(exits, 0);
    expect(find.text(AppStrings.proceed), findsOneWidget);
    expect(find.text('Ali'), findsOneWidget);
  });

  testWidgets('takvim Türkçedir', (tester) async {
    await pumpBooking(tester);
    await tester.tap(find.text(service.name));
    await tester.pumpAndSettle();

    expect(find.text('Pzt'), findsOneWidget);
    expect(find.text('Mon'), findsNothing);
  });

  testWidgets('gönderirken özet ve bekleme göstergesi ekranda kalır',
      (tester) async {
    final gate = Completer<void>();
    appointments.createGate = gate.future;
    await pumpBooking(tester);
    await toConfirm(tester);

    await tester.tap(find.widgetWithText(
        ElevatedButton, AppStrings.bookAppointment));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Özet'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.bookingSuccess), findsOneWidget);
  });

  testWidgets('hizmetler yüklenemezse hata ve tekrar dene gösterilir',
      (tester) async {
    services.error = Exception('ağ yok');
    await pumpBooking(tester);

    expect(find.text(AppStrings.servicesFailed), findsOneWidget);

    services.error = null;
    await tester.tap(find.text(AppStrings.retry));
    await tester.pumpAndSettle();
    expect(find.text(service.name), findsOneWidget);
  });
}
