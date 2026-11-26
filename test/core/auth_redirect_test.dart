import 'package:flutter_test/flutter_test.dart';
import 'package:kuafor_app/core/router/app_router.dart';

void main() {
  group('authRedirect', () {
    test('oturum yokken dashboard login sayfasına yönlenir', () {
      final r = authRedirect(uri: Uri.parse('/dashboard'), isLoggedIn: false);
      expect(r, '/login?from=%2Fdashboard');
    });

    test('oturum varken dashboard açılır', () {
      expect(authRedirect(uri: Uri.parse('/dashboard'), isLoggedIn: true),
          isNull);
    });

    test('alt yollar da korunur', () {
      expect(
        authRedirect(uri: Uri.parse('/dashboard/x'), isLoggedIn: false),
        startsWith('/login'),
      );
    });

    test('benzer isimli yollar korunmaz', () {
      expect(authRedirect(uri: Uri.parse('/dashboardx'), isLoggedIn: false),
          isNull);
    });

    test('müşteri ekranları oturum istemez', () {
      for (final p in ['/', '/?koltuk=2', '/book']) {
        expect(authRedirect(uri: Uri.parse(p), isLoggedIn: false), isNull);
      }
    });

    test('giriş yapmışken login sayfası dashboarda yönlenir', () {
      expect(authRedirect(uri: Uri.parse('/login'), isLoggedIn: true),
          '/dashboard');
    });
  });
}
