import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../features/admin/presentation/bloc/admin_access_cubit.dart';
import '../../features/admin/presentation/screens/admin_home_screen.dart';
import '../../features/admin/presentation/screens/admin_shell.dart';
import '../../features/appointment/presentation/screens/booking_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/sign_up_screen.dart';
import '../../features/catalog/presentation/bloc/catalog_admin_cubit.dart';
import '../../features/catalog/presentation/screens/catalog_admin_screen.dart';
import '../../features/catalog/presentation/screens/catalog_screen.dart';
import '../../features/dashboard/presentation/screens/master_dashboard_screen.dart';
import '../../features/salon/domain/repositories/i_salon_repository.dart';
import '../../features/salon/domain/services/salon_availability.dart';
import '../../features/salon/presentation/bloc/owner_salon_cubit.dart';
import '../../features/salon/presentation/bloc/salon_discovery_cubit.dart';
import '../../features/salon/presentation/screens/salon_discovery_screen.dart';
import '../../features/salon/presentation/screens/salon_settings_screen.dart';
import '../../features/salon/presentation/screens/salon_setup_screen.dart';
import '../../features/salon/presentation/widgets/salon_gate.dart';
import '../../features/service/presentation/bloc/service_admin_cubit.dart';
import '../../features/service/presentation/screens/service_admin_screen.dart';
import '../../features/staff/presentation/bloc/staff_admin_cubit.dart';
import '../../features/staff/presentation/bloc/staff_detail_cubit.dart';
import '../../features/staff/presentation/screens/staff_admin_screen.dart';
import '../../features/staff/presentation/screens/staff_detail_screen.dart';
import '../constants/app_strings.dart';
import '../di/injection_container.dart';
import 'salon_paths.dart';

/// Personel oturumu gerektiren yollar. `/admin` için ayrıca yönetici yetkisi
/// gerekir; onu panel açılırken [AdminShell] kontrol eder.
const _protectedPrefixes = ['/dashboard', '/admin', '/salon-kur'];

/// Salonunu ekle akışının başlangıcı (giriş gerekir).
const salonSetupPath = '/salon-kur';

/// Saf yönlendirme kararı — test edilebilir olması için ayrı tutuldu.
String? authRedirect({required Uri uri, required bool isLoggedIn}) {
  final path = uri.path;
  final isProtected = _protectedPrefixes.any(
    (p) => path == p || path.startsWith('$p/'),
  );

  if (isProtected && !isLoggedIn) {
    return Uri(path: '/login', queryParameters: {'from': uri.toString()})
        .toString();
  }
  if ((path == '/login' || path == '/kayit') && isLoggedIn) {
    // Giriş anında router login sayfasından kendisi yönlendirir; istenen
    // sayfa burada da korunmalı.
    return safeRedirectTarget(uri.queryParameters['from']);
  }
  return null;
}

/// Giriş sonrası gidilecek yer. Sadece uygulama içi yollara izin verilir
/// (açık yönlendirme yok); `/login`'e geri dönmek döngü olur.
String safeRedirectTarget(String? target) {
  if (target == null ||
      !target.startsWith('/') ||
      target.startsWith('//') ||
      target.contains(r'\')) {
    return '/dashboard';
  }
  final uri = Uri.tryParse(target);
  if (uri == null || uri.path == '/login' || uri.path == '/kayit') {
    return '/dashboard';
  }
  return target;
}

class AppRouter {
  AppRouter._();

  static final _authRefresh = _AuthRefresh(
    Supabase.instance.client.auth.onAuthStateChange,
  );

  static final GoRouter router = GoRouter(
    initialLocation: '/',
    debugLogDiagnostics: false,
    refreshListenable: _authRefresh,
    redirect: (context, state) => authRedirect(
      uri: state.uri,
      isLoggedIn: Supabase.instance.client.auth.currentSession != null,
    ),
    routes: [
      /// Berber bul (açılış ekranı)
      GoRoute(
        path: '/',
        name: 'discovery',
        builder: (context, state) => BlocProvider(
          create: (_) => sl<SalonDiscoveryCubit>()..load(),
          child: SalonDiscoveryScreen(
            onSelect: (salon) => context.go(salonPath(salon.slug)),
            // push: randevudan geri gelince liste ve konum kaybolmasın.
            onBook: (salon, date) =>
                context.push(bookingPath(salon.slug, date: date)),
            onDirections: (salon) => _openExternal(
              context,
              SalonAvailability.directionsUri(salon),
              AppStrings.directionsFailed,
            ),
            onCall: (salon) => _openExternal(
              context,
              SalonAvailability.phoneUri(salon),
              AppStrings.callFailed,
            ),
            onStaffLogin: () => context.go('/dashboard'),
            onAddSalon: () => context.go(salonSetupPath),
          ),
        ),
      ),

      /// Salon sayfası; koltuk etiketi: /s/<salon>?koltuk=1
      GoRoute(
        path: '/s/:slug',
        name: 'salon',
        builder: (context, state) {
          final slug = state.pathParameters['slug']!;
          final koltuk = state.uri.queryParameters['koltuk'];
          return SalonGate(
            slug: slug,
            repository: sl<ISalonRepository>(),
            onDiscover: () => context.go('/'),
            builder: (context, salon) => CatalogScreen(
              salon: salon,
              koltukId: koltuk,
              onBook: (style) => context.go(bookingPath(slug, style: style)),
              onBack: () => context.go('/'),
              onStaffLogin: () => context.go('/dashboard'),
            ),
          );
        },
        routes: [
          /// Randevu alma ekranı
          GoRoute(
            path: 'book',
            name: 'book',
            builder: (context, state) {
              final slug = state.pathParameters['slug']!;
              final style = state.uri.queryParameters['model'];
              final date =
                  parseBookingDate(state.uri.queryParameters['tarih']);
              return SalonGate(
                slug: slug,
                repository: sl<ISalonRepository>(),
                onDiscover: () => context.go('/'),
                builder: (context, salon) => BookingScreen(
                  salonId: salon.id,
                  homePath: salonPath(slug),
                  styleName: style,
                  initialDate: date,
                ),
              );
            },
          ),
        ],
      ),

      /// Eski randevu bağlantısı: salon belli olmadığından listeye döner.
      GoRoute(path: '/book', redirect: (_, __) => '/'),

      /// Personel girişi (Supabase Auth)
      GoRoute(
        path: '/login',
        name: 'login',
        builder: (context, state) =>
            LoginScreen(redirectTo: state.uri.queryParameters['from']),
      ),

      /// Berber hesabı oluşturma; ardından salon kurulumu.
      GoRoute(
        path: '/kayit',
        name: 'sign-up',
        builder: (context, state) {
          final from = state.uri.queryParameters['from'] ?? salonSetupPath;
          return SignUpScreen(
            onSignedUp: () => context.go(safeRedirectTarget(from)),
            onLogin: () => context.go(
              Uri(path: '/login', queryParameters: {'from': from}).toString(),
            ),
            onBack: () => context.go('/'),
          );
        },
      ),

      /// Salonunu kur (oturum gerekli; salonu olan panele geçer).
      GoRoute(
        path: salonSetupPath,
        name: 'salon-setup',
        builder: (context, state) => BlocProvider(
          create: (_) => sl<OwnerSalonCubit>()..load(),
          child: SalonSetupScreen(
            onDone: () => context.go(AdminSection.salon.path),
            onBack: () => context.go('/'),
          ),
        ),
      ),

      /// Eski PIN bağlantıları için geriye dönük uyumluluk
      GoRoute(path: '/pin', redirect: (_, __) => '/login'),

      /// Usta yönetim paneli (oturum gerekli)
      GoRoute(
        path: '/dashboard',
        name: 'dashboard',
        builder: (context, state) => const MasterDashboardScreen(),
      ),

      /// Yönetim paneli (oturum + yönetici yetkisi gerekli)
      GoRoute(
        path: AdminSection.home.path,
        name: 'admin',
        builder: (context, state) => _adminPage(
          context,
          AdminSection.home,
          (context) => AdminHomeScreen(
            onSelect: (section) => context.go(section.path),
          ),
        ),
      ),
      GoRoute(
        path: AdminSection.salon.path,
        name: 'admin-salon',
        builder: (context, state) => _adminPage(
          context,
          AdminSection.salon,
          (_) => BlocProvider(
            create: (_) => sl<OwnerSalonCubit>()..load(),
            child: const SalonSettingsScreen(),
          ),
        ),
      ),
      GoRoute(
        path: AdminSection.services.path,
        name: 'admin-services',
        builder: (context, state) => _adminPage(
          context,
          AdminSection.services,
          (_) => BlocProvider(
            create: (_) => sl<ServiceAdminCubit>()..load(),
            child: const ServiceAdminScreen(),
          ),
        ),
      ),
      GoRoute(
        path: AdminSection.staff.path,
        name: 'admin-staff',
        builder: (context, state) => _adminPage(
          context,
          AdminSection.staff,
          (context) => BlocProvider(
            create: (_) => sl<StaffAdminCubit>()..load(),
            child: StaffAdminScreen(
              onOpen: (staff) =>
                  context.go('${AdminSection.staff.path}/${staff.id}'),
            ),
          ),
        ),
      ),
      GoRoute(
        path: AdminSection.catalog.path,
        name: 'admin-catalog',
        builder: (context, state) => _adminPage(
          context,
          AdminSection.catalog,
          (_) => BlocProvider(
            create: (_) => sl<CatalogAdminCubit>()..load(),
            child: const CatalogAdminScreen(),
          ),
        ),
      ),
      GoRoute(
        path: '${AdminSection.staff.path}/:id',
        name: 'admin-staff-detail',
        builder: (context, state) => _adminPage(
          context,
          AdminSection.staff,
          (_) => BlocProvider(
            create: (_) =>
                sl<StaffDetailCubit>(param1: state.pathParameters['id']!)
                  ..load(),
            child: const StaffDetailScreen(),
          ),
          subPage: true,
        ),
      ),
    ],
  );

  /// Harita veya arama: telefonda ilgili uygulama, bilgisayarda yeni sekme
  /// açılır. Açılamazsa [failure] gösterilir.
  static Future<void> _openExternal(
    BuildContext context,
    Uri? uri,
    String failure,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    var opened = false;
    if (uri != null) {
      try {
        opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {
        opened = false;
      }
    }
    if (!opened) {
      messenger.showSnackBar(SnackBar(content: Text(failure)));
    }
  }

  /// [subPage]: bölümün alt sayfası; geri düğmesi bölüme döner.
  static Widget _adminPage(
    BuildContext context,
    AdminSection section,
    WidgetBuilder builder, {
    bool subPage = false,
  }) {
    return BlocProvider(
      create: (_) => sl<AdminAccessCubit>()..check(),
      child: AdminShell(
        section: section,
        onSelect: (target) => context.go(target.path),
        onExit: () => context.go(subPage ? section.path : '/dashboard'),
        exitTooltip:
            subPage ? AppStrings.backToStaff : AppStrings.backToDashboard,
        subPage: subPage,
        builder: builder,
      ),
    );
  }
}

/// Supabase oturum değişikliklerinde router'ı yeniden değerlendirir
/// (ör. çıkış yapıldığında veya oturum süresi dolduğunda login'e atar).
class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh(Stream<AuthState> stream) {
    _sub = stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<AuthState> _sub;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
