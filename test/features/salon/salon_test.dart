import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuafor_app/core/constants/app_strings.dart';
import 'package:kuafor_app/core/router/salon_paths.dart';
import 'package:kuafor_app/core/theme/app_theme.dart';
import 'package:kuafor_app/core/utils/locale_setup.dart';
import 'package:kuafor_app/features/salon/domain/services/salon_availability.dart';
import 'package:kuafor_app/features/salon/data/location/location_service.dart';
import 'package:kuafor_app/features/salon/domain/entities/salon_entity.dart';
import 'package:kuafor_app/features/salon/domain/repositories/i_salon_repository.dart';
import 'package:kuafor_app/features/salon/domain/services/i_location_service.dart';
import 'package:kuafor_app/features/salon/presentation/bloc/salon_discovery_cubit.dart';
import 'package:kuafor_app/features/salon/presentation/screens/salon_discovery_screen.dart';
import 'package:kuafor_app/features/salon/presentation/widgets/salon_gate.dart';

const _near = GeoPoint(41.0, 29.0);

const _salon = SalonEntity(
  id: 'a', slug: 'usta', name: 'Usta Berber', city: 'İstanbul',
  district: 'Kadıköy', distanceKm: 0.85,
);

class _Salons implements ISalonRepository {
  List<SalonEntity> salons = [_salon];
  Object? error;
  final searches = <({GeoPoint? near, String? search})>[];

  /// Sıradaki aramaların yanıtını elle vermek için.
  final pending = <Completer<List<SalonEntity>>>[];
  bool manual = false;

  @override
  Future<List<SalonEntity>> findSalons({GeoPoint? near, String? search}) {
    searches.add((near: near, search: search));
    if (manual) {
      pending.add(Completer());
      return pending.last.future;
    }
    final failure = error;
    return failure != null ? Future.error(failure) : Future.value(salons);
  }

  @override
  Future<SalonEntity?> getSalon(String slug) async {
    final failure = error;
    if (failure != null) throw failure;
    return salons.where((s) => s.slug == slug).firstOrNull;
  }
}

class _Location implements ILocationService {
  Object? error;
  int requests = 0;

  @override
  Future<GeoPoint> currentLocation() async {
    requests++;
    final failure = error;
    if (failure != null) throw failure;
    return _near;
  }
}

void main() {
  setUpAll(initLocales);

  group('uzaklık yazımı', () {
    String? format(double? km) => SalonEntity(
          id: 'a', slug: 'a', name: 'a', distanceKm: km,
        ).formattedDistance;

    test('1 km altı metre, üstü virgüllü km', () {
      expect(format(null), isNull);
      expect(format(0.853), '850 m');
      expect(format(0.999), '1,0 km');
      expect(format(2.44), '2,4 km');
      expect(format(38.6), '39 km');
    });
  });

  test('salon adresleri', () {
    expect(salonPath('usta-berber'), '/s/usta-berber');
    expect(bookingPath('usta'), '/s/usta/book');
    final uri = Uri.parse(bookingPath('usta', style: 'Saç & Sakal'));
    expect(uri.path, '/s/usta/book');
    expect(uri.queryParameters['model'], 'Saç & Sakal');
  });

  test('tarayıcı dışında konum desteklenmediğini söyler', () async {
    await expectLater(
      createLocationService().currentLocation(),
      throwsA(isA<LocationException>()),
    );
  });

  group('SalonDiscoveryCubit', () {
    late _Salons salons;
    late _Location location;
    late SalonDiscoveryCubit cubit;

    setUp(() {
      salons = _Salons();
      location = _Location();
      cubit = SalonDiscoveryCubit(salons, location, refreshEvery: null);
    });

    tearDown(() => cubit.close());

    test('açılışta konum istemez', () async {
      await cubit.load();

      expect(location.requests, 0);
      expect(salons.searches.single.near, isNull);
      expect(cubit.state.salons, [_salon]);
    });

    test('en yakın istenince konumla arar ve sonraki aramada korur', () async {
      await cubit.findNearest();
      await cubit.search('kadıköy');

      expect(salons.searches.map((s) => s.near), [_near, _near]);
      expect(salons.searches.last.search, 'kadıköy');
      expect(cubit.state.locating, isFalse);
    });

    test('konum alınamazsa liste kalır, nedeni bildirilir', () async {
      await cubit.load();
      location.error = const LocationException(AppStrings.locationDenied);

      await cubit.findNearest();

      expect(cubit.state.locationMessage, AppStrings.locationDenied);
      expect(cubit.state.salons, [_salon]);
      expect(cubit.state.locating, isFalse);
    });

    test('geç gelen eski arama yanıtı yok sayılır', () async {
      salons.manual = true;
      final first = cubit.search('eski');
      final second = cubit.search('yeni');

      salons.pending[1].complete(const []);
      await second;
      salons.pending[0].complete([_salon]);
      await first;

      expect(cubit.state.search, 'yeni');
      expect(cubit.state.salons, isEmpty);
    });

    test('hemen boş: konumla arar ve en erken boşu öne alır', () async {
      final late = SalonEntity(
        id: 'g', slug: 'g', name: 'Geç', distanceKm: 0.2,
        nextFreeAt: DateTime(2030, 1, 7, 15),
      );
      final early = SalonEntity(
        id: 'e', slug: 'e', name: 'Erken', distanceKm: 2,
        nextFreeAt: DateTime(2030, 1, 7, 10, 30),
      );
      salons.salons = [late, early];

      await cubit.findFreeNow();

      expect(salons.searches.single.near, _near);
      expect(cubit.state.sort, SalonSort.soonest);
      expect(cubit.state.visibleSalons, [early, late]);

      cubit.setSort(SalonSort.nearest);
      expect(cubit.state.visibleSalons, [late, early]);
    });

    test('hemen boş: konum alınamazsa en erken sırası yine uygulanır',
        () async {
      await cubit.load();
      location.error = const LocationException(AppStrings.locationDenied);

      await cubit.findFreeNow();

      expect(cubit.state.sort, SalonSort.soonest);
      expect(cubit.state.locationMessage, AppStrings.locationDenied);
      expect(cubit.state.salons, [_salon]);
    });

    test('bugün boş süzgeci kontrol saatine göre çalışır', () async {
      final today = SalonEntity(
        id: 't', slug: 't', name: 'Bugün',
        nextFreeAt: DateTime(2030, 1, 7, 18),
      );
      final tomorrow = SalonEntity(
        id: 'y', slug: 'y', name: 'Yarın',
        nextFreeAt: DateTime(2030, 1, 8, 9),
      );
      salons.salons = [today, tomorrow, _salon];
      final clocked = SalonDiscoveryCubit(
        salons, location,
        clock: () => DateTime(2030, 1, 7, 10),
        refreshEvery: null,
      );
      addTearDown(clocked.close);

      await clocked.load();
      clocked.setOnlyToday(true);

      expect(clocked.state.visibleSalons, [today]);
      expect(clocked.state.salons, hasLength(3));
    });

    test('sessiz yenileme yükleniyor göstermez, hata olursa listeyi korur',
        () async {
      await cubit.load();
      final states = <SalonDiscoveryState>[];
      final sub = cubit.stream.listen(states.add);
      addTearDown(sub.cancel);

      salons.error = Exception('ağ yok');
      await cubit.refresh();

      expect(states.where((s) => s.loading), isEmpty);
      expect(cubit.state.salons, [_salon]);
      expect(cubit.state.failed, isFalse);

      salons.error = null;
      salons.salons = const [];
      await cubit.refresh();
      expect(cubit.state.salons, isEmpty);
    });

    test('ekran açıkken belirli aralıkla kendiliğinden yeniler', () async {
      final auto = SalonDiscoveryCubit(
        salons, location,
        refreshEvery: const Duration(milliseconds: 20),
      );
      await auto.load();
      final before = salons.searches.length;

      await Future<void>.delayed(const Duration(milliseconds: 70));
      expect(salons.searches.length, greaterThan(before));

      await auto.close();
      final after = salons.searches.length;
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(salons.searches.length, after);
    });
  });

  group('ekranlar', () {
    late _Salons salons;
    late _Location location;

    setUp(() {
      salons = _Salons();
      location = _Location();
    });

    final booked = <(SalonEntity, DateTime?)>[];
    final directions = <SalonEntity>[];
    final called = <SalonEntity>[];

    Future<List<SalonEntity>> pumpDiscovery(WidgetTester tester) async {
      // Dar telefon genişliği (taşma kontrolü); uzun ekran, kartlar
      // kaydırmadan görünsün.
      tester.view.physicalSize = const Size(320, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      booked.clear();
      directions.clear();
      called.clear();

      final selected = <SalonEntity>[];
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark,
        home: BlocProvider(
          create: (_) => SalonDiscoveryCubit(
            salons, location,
            clock: () => DateTime(2030, 1, 7, 10),
            refreshEvery: null,
          )..load(),
          child: SalonDiscoveryScreen(
            onSelect: selected.add,
            onBook: (salon, date) => booked.add((salon, date)),
            onDirections: directions.add,
            onCall: called.add,
            onStaffLogin: () {},
          ),
        ),
      ));
      await tester.pumpAndSettle();
      return selected;
    }

    testWidgets('ilk boş saati gösterir, randevu ve yol tarifi açar',
        (tester) async {
      final next = DateTime(2030, 1, 7, 14, 30);
      final salon = SalonEntity(
        id: 'b', slug: 'b', name: 'Moda Berber', distanceKm: 0.5,
        location: const GeoPoint(40.98, 29.02),
        nextFreeAt: next, freeSlotsToday: 3, minPrice: 150,
      );
      salons.salons = [salon];
      await pumpDiscovery(tester);

      expect(find.text('Bugün 14:30 boş'), findsOneWidget);
      expect(find.text('Bugün 3 boş saat'), findsOneWidget);
      expect(find.text('Yürüyerek 6 dk'), findsOneWidget);
      expect(find.text('En ucuz ₺150'), findsOneWidget);

      await tester.tap(find.text(AppStrings.bookSalon));
      expect(booked.single, (salon, next));

      await tester.tap(find.text(AppStrings.directions));
      expect(directions.single, salon);
    });

    testWidgets('bir saat içindeki boşluk "hemen" diye öne çıkar',
        (tester) async {
      salons.salons = [
        SalonEntity(
          id: 'h', slug: 'h', name: 'Hızlı',
          nextFreeAt: DateTime(2030, 1, 7, 10, 30),
        ),
        _salon,
      ];
      await pumpDiscovery(tester);

      expect(find.text(AppStrings.freeNow('10:30')), findsOneWidget);
      // Boş saati olmayan ve konumu olmayanda yol tarifi yok.
      expect(find.text(AppStrings.noFreeSlots), findsOneWidget);
      expect(find.text(AppStrings.directions), findsNothing);
    });

    testWidgets('rehber salonu: randevu yok, ara ve yol tarifi var, kaynak yazar',
        (tester) async {
      const directory = SalonEntity(
        id: 'r', slug: 'osm-n1', name: 'Rehber Kuaför', distanceKm: 0.3,
        location: GeoPoint(41, 29), phone: '0212 555 12 34',
        openingHours: 'Mo-Fr 09:00-19:00',
        bookingEnabled: false, fromDirectory: true,
      );
      salons.salons = [directory, _salon];
      final selected = await pumpDiscovery(tester);

      // Katılan salon önce.
      final joinedTop = tester.getTopLeft(find.text('Usta Berber')).dy;
      final directoryTop = tester.getTopLeft(find.text('Rehber Kuaför')).dy;
      expect(joinedTop, lessThan(directoryTop));

      expect(find.text(AppStrings.noOnlineBooking), findsOneWidget);
      expect(find.text('Pzt-Cum 09:00-19:00'), findsOneWidget);
      expect(find.text(AppStrings.osmAttribution), findsOneWidget);
      // Randevu düğmesi yalnızca katılan salonda.
      expect(find.text(AppStrings.bookSalon), findsOneWidget);

      await tester.tap(find.text('Rehber Kuaför'));
      expect(selected, isEmpty);

      await tester.tap(find.text(AppStrings.callSalon));
      expect(called.single, directory);
      await tester.tap(find.text(AppStrings.directions));
      expect(directions.single, directory);
    });

    testWidgets('bugün boş süzgeci boş kalırsa tüm günlere dönülebilir',
        (tester) async {
      await pumpDiscovery(tester);

      await tester.tap(find.text(AppStrings.onlyToday));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.noSalonsToday), findsOneWidget);

      await tester.tap(find.text(AppStrings.showAllDays));
      await tester.pumpAndSettle();
      expect(find.text('Usta Berber'), findsOneWidget);
    });

    testWidgets('hemen boş düğmesi konumla en erken sırasına geçer',
        (tester) async {
      await pumpDiscovery(tester);

      await tester.tap(find.text(AppStrings.findFreeNow));
      await tester.pumpAndSettle();

      expect(salons.searches.last.near, _near);
      final chip = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, AppStrings.sortSoonest),
      );
      expect(chip.selected, isTrue);
    });

    testWidgets('salonu uzaklığıyla listeler ve seçtirir', (tester) async {
      final selected = await pumpDiscovery(tester);

      expect(find.text('850 m'), findsOneWidget);
      await tester.tap(find.text('Usta Berber'));
      expect(selected, [_salon]);
    });

    testWidgets('en yakın düğmesi konumla yeniden arar', (tester) async {
      await pumpDiscovery(tester);

      await tester.tap(find.text(AppStrings.showNearest));
      await tester.pumpAndSettle();

      expect(salons.searches.last.near, _near);
      expect(find.text(AppStrings.refreshLocation), findsOneWidget);
    });

    testWidgets('yüklenemezse tekrar denenebilir', (tester) async {
      salons.error = Exception('ağ yok');
      await pumpDiscovery(tester);
      expect(find.text(AppStrings.salonsFailed), findsOneWidget);

      salons.error = null;
      await tester.tap(find.text(AppStrings.retry));
      await tester.pumpAndSettle();
      expect(find.text('Usta Berber'), findsOneWidget);
    });

    testWidgets('SalonGate salonu çözer; yoksa bulunamadı der',
        (tester) async {
      Widget gate(String slug) => MaterialApp(
            home: SalonGate(
              slug: slug,
              repository: salons,
              onDiscover: () {},
              builder: (_, salon) => Text('açıldı: ${salon.id}'),
            ),
          );

      await tester.pumpWidget(gate('usta'));
      await tester.pumpAndSettle();
      expect(find.text('açıldı: a'), findsOneWidget);

      await tester.pumpWidget(gate('yok'));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.salonNotFound), findsOneWidget);
    });
  });
}
