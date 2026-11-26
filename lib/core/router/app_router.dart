import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../features/appointment/presentation/screens/booking_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/catalog/presentation/screens/catalog_screen.dart';
import '../../features/dashboard/presentation/screens/master_dashboard_screen.dart';

/// Personel oturumu gerektiren yollar.
const _protectedPrefixes = ['/dashboard'];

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
  if (path == '/login' && isLoggedIn) {
    return '/dashboard';
  }
  return null;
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
      /// Koltuk Başı Katalog — ?koltuk=1 veya ?koltuk=2
      GoRoute(
        path: '/',
        name: 'catalog',
        builder: (context, state) {
          final koltuk = state.uri.queryParameters['koltuk'] ?? '1';
          return CatalogScreen(koltukId: koltuk);
        },
      ),

      /// Randevu alma ekranı
      GoRoute(
        path: '/book',
        name: 'book',
        builder: (context, state) {
          final preselectedServiceId =
              state.uri.queryParameters['service'];
          return BookingScreen(preselectedServiceId: preselectedServiceId);
        },
      ),

      /// Personel girişi (Supabase Auth)
      GoRoute(
        path: '/login',
        name: 'login',
        builder: (context, state) =>
            LoginScreen(redirectTo: state.uri.queryParameters['from']),
      ),

      /// Eski PIN bağlantıları için geriye dönük uyumluluk
      GoRoute(path: '/pin', redirect: (_, __) => '/login'),

      /// Usta yönetim paneli (oturum gerekli)
      GoRoute(
        path: '/dashboard',
        name: 'dashboard',
        builder: (context, state) => const MasterDashboardScreen(),
      ),
    ],
  );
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
