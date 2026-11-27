import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuafor_app/core/constants/app_strings.dart';
import 'package:kuafor_app/core/errors/failures.dart';
import 'package:kuafor_app/core/theme/app_theme.dart';
import 'package:kuafor_app/features/salon/domain/entities/owner_salon.dart';
import 'package:kuafor_app/features/salon/domain/entities/salon_entity.dart';
import 'package:kuafor_app/features/salon/domain/repositories/i_owner_salon_repository.dart';
import 'package:kuafor_app/features/salon/domain/services/i_location_service.dart';
import 'package:kuafor_app/features/salon/domain/services/salon_form_validator.dart';
import 'package:kuafor_app/features/salon/presentation/bloc/owner_salon_cubit.dart';
import 'package:kuafor_app/features/salon/presentation/screens/salon_settings_screen.dart';
import 'package:kuafor_app/features/salon/presentation/screens/salon_setup_screen.dart';

const _here = GeoPoint(40.54, 41.99);

OwnerSalon _owner(SalonPublishStatus status, {GeoPoint? location}) =>
    OwnerSalon(
      salon: SalonEntity(
        id: 's1', slug: 'bay-salon', name: 'Bay Salon', city: 'Erzurum',
        district: 'Oltu', location: location,
      ),
      status: status,
    );

class _Repo implements IOwnerSalonRepository {
  OwnerSalon? salon;
  Object? error;
  SalonDraft? registered;
  SalonDraft? updated;
  int publishRequests = 0;

  @override
  Future<OwnerSalon?> getMySalon() async => salon;

  @override
  Future<String> register(SalonDraft draft) async {
    if (error != null) throw error!;
    registered = draft;
    salon = _owner(SalonPublishStatus.draft, location: draft.location);
    return 'bay-salon';
  }

  @override
  Future<void> update(String salonId, SalonDraft draft) async {
    if (error != null) throw error!;
    updated = draft;
  }

  @override
  Future<SalonPublishStatus> requestPublish() async {
    if (error != null) throw error!;
    publishRequests++;
    salon = _owner(SalonPublishStatus.pending, location: salon?.salon.location);
    return SalonPublishStatus.pending;
  }
}

class _Location implements ILocationService {
  Object? error;
  @override
  Future<GeoPoint> currentLocation() async {
    if (error != null) throw error!;
    return _here;
  }
}

void main() {
  group('SalonFormValidator', () {
    test('ad zorunlu, 2-80 karakter', () {
      expect(SalonFormValidator.salonName(' a '), isNotNull);
      expect(SalonFormValidator.salonName('Bay Salon'), isNull);
      expect(SalonFormValidator.ownerName(''), isNotNull);
    });

    test('telefon isteğe bağlı ama yazılırsa en az 10 rakam', () {
      expect(SalonFormValidator.phone(''), isNull);
      expect(SalonFormValidator.phone('0507 000 83 32'), isNull);
      expect(SalonFormValidator.phone('12345'), isNotNull);
    });

    test('mesai saatleri', () {
      expect(SalonFormValidator.time('9.00'), isNull);
      expect(SalonFormValidator.time('25:00'), isNotNull);
      expect(SalonFormValidator.workingEnd('09:00', '20:00'), isNull);
      expect(SalonFormValidator.workingEnd('20:00', '09:00'), isNotNull);
    });
  });

  group('OwnerSalonCubit', () {
    late _Repo repo;
    late _Location location;
    late OwnerSalonCubit cubit;

    setUp(() {
      repo = _Repo();
      location = _Location();
      cubit = OwnerSalonCubit(repo, location);
    });
    tearDown(() => cubit.close());

    test('salonu yoksa kurulum formu için boş yüklenir', () async {
      await cubit.load();
      expect(cubit.state.loading, isFalse);
      expect(cubit.state.salon, isNull);
    });

    test('alınan konumla salonu kurar', () async {
      await cubit.load();
      await cubit.locate();
      await cubit.register(const SalonDraft(name: 'Bay Salon', ownerName: 'Ali'));

      expect(repo.registered!.location, _here);
      expect(cubit.state.registeredSlug, 'bay-salon');
      expect(cubit.state.salon!.status, SalonPublishStatus.draft);
      expect(cubit.state.message, AppStrings.salonCreated);
    });

    test('sunucu hatası mesaj olarak gösterilir, form kalır', () async {
      await cubit.load();
      repo.error = const ServerFailure('Bu hesabın zaten bir salonu var');

      await cubit.register(const SalonDraft(name: 'Bay', ownerName: 'Ali'));

      expect(cubit.state.saving, isFalse);
      expect(cubit.state.registeredSlug, isNull);
      expect(cubit.state.message, 'Bu hesabın zaten bir salonu var');
    });

    test('konum alınamazsa nedeni söylenir', () async {
      location.error = const LocationException(AppStrings.locationDenied);
      await cubit.locate();
      expect(cubit.state.locating, isFalse);
      expect(cubit.state.message, AppStrings.locationDenied);
    });

    test('kayıtlı konum korunur, yenisi alınınca o kaydedilir', () async {
      repo.salon = _owner(SalonPublishStatus.draft, location: const GeoPoint(1, 2));
      await cubit.load();

      await cubit.save(const SalonDraft(name: 'Bay Salon'));
      expect(repo.updated!.location, const GeoPoint(1, 2));

      await cubit.locate();
      await cubit.save(const SalonDraft(name: 'Bay Salon'));
      expect(repo.updated!.location, _here);
    });

    test('yayın başvurusu durumu "onay bekliyor" yapar', () async {
      repo.salon = _owner(SalonPublishStatus.draft, location: _here);
      await cubit.load();

      await cubit.requestPublish();

      expect(repo.publishRequests, 1);
      expect(cubit.state.salon!.status, SalonPublishStatus.pending);
      expect(cubit.state.message, AppStrings.publishRequested);
    });
  });

  group('ekranlar', () {
    Future<void> pump(WidgetTester tester, Widget child, _Repo repo) async {
      tester.view.physicalSize = const Size(360, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark,
        home: BlocProvider(
          create: (_) => OwnerSalonCubit(repo, _Location())..load(),
          child: child,
        ),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('kurulum formu doldurulunca salon kurulur ve panele geçilir',
        (tester) async {
      final repo = _Repo();
      var done = 0;
      await pump(
        tester,
        Scaffold(body: SalonSetupScreen(onDone: () => done++, onBack: () {})),
        repo,
      );

      await tester.tap(find.text(AppStrings.createSalon));
      await tester.pump();
      expect(repo.registered, isNull, reason: 'boş form gönderilmez');

      await tester.enterText(
          find.widgetWithText(TextFormField, AppStrings.salonName), 'Bay Salon');
      await tester.enterText(
          find.widgetWithText(TextFormField, AppStrings.ownerName), 'Ali Usta');
      await tester.tap(find.text(AppStrings.useCurrentLocation));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppStrings.createSalon));
      await tester.pumpAndSettle();

      expect(repo.registered!.name, 'Bay Salon');
      expect(repo.registered!.ownerName, 'Ali Usta');
      expect(repo.registered!.workingStart, '09:00');
      expect(repo.registered!.location, _here);
      expect(done, 1);
    });

    testWidgets('salonu olan kullanıcıya panele geçmesi söylenir',
        (tester) async {
      final repo = _Repo()..salon = _owner(SalonPublishStatus.draft);
      var done = 0;
      await pump(
        tester,
        Scaffold(body: SalonSetupScreen(onDone: () => done++, onBack: () {})),
        repo,
      );

      expect(find.text(AppStrings.salonAlreadyHas), findsOneWidget);
      await tester.tap(find.text(AppStrings.goToPanel));
      expect(done, 1);
    });

    testWidgets('ayarlar: taslak salon yayına başvurur', (tester) async {
      final repo = _Repo()
        ..salon = _owner(SalonPublishStatus.draft, location: _here);
      await pump(tester, const Scaffold(body: SalonSettingsScreen()), repo);

      expect(find.text(AppStrings.statusDraft), findsOneWidget);
      await tester.tap(find.text(AppStrings.requestPublish));
      await tester.pumpAndSettle();

      expect(repo.publishRequests, 1);
      expect(find.text(AppStrings.statusPending), findsOneWidget);
      expect(find.text(AppStrings.requestPublish), findsNothing);
    });
  });
}
