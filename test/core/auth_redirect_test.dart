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

    test('oturum yokken panel yolları login sayfasına yönlenir', () {
      for (final p in ['/admin', '/admin/services']) {
        expect(
          authRedirect(uri: Uri.parse(p), isLoggedIn: false),
          Uri(path: '/login', queryParameters: {'from': p}).toString(),
        );
      }
    });

    test('oturum varken panel yolları açılır (yetkiyi panel kontrol eder)', () {
      expect(authRedirect(uri: Uri.parse('/admin/services'), isLoggedIn: true),
          isNull);
    });

    test('benzer isimli panel yolu korunmaz', () {
      expect(authRedirect(uri: Uri.parse('/administrator'), isLoggedIn: false),
          isNull);
    });

    test('girişten sonra istenen sayfa korunur', () {
      final login = authRedirect(
        uri: Uri.parse('/admin/services'),
        isLoggedIn: false,
      )!;
      expect(authRedirect(uri: Uri.parse(login), isLoggedIn: true),
          '/admin/services');
    });

    test('salon kurulumu giriş ister, kayıt sayfası istemez', () {
      expect(authRedirect(uri: Uri.parse('/salon-kur'), isLoggedIn: false),
          '/login?from=%2Fsalon-kur');
      expect(authRedirect(uri: Uri.parse('/salon-kur'), isLoggedIn: true),
          isNull);
      expect(authRedirect(uri: Uri.parse('/kayit'), isLoggedIn: false),
          isNull);
    });

    test('giriş yapmışken kayıt sayfası istenen yere geçer', () {
      expect(
        authRedirect(
          uri: Uri.parse('/kayit?from=%2Fsalon-kur'),
          isLoggedIn: true,
        ),
        '/salon-kur',
      );
      expect(authRedirect(uri: Uri.parse('/kayit'), isLoggedIn: true),
          '/dashboard');
    });
  });

  group('safeRedirectTarget', () {
    test('uygulama içi yolu kabul eder', () {
      expect(safeRedirectTarget('/admin'), '/admin');
    });

    test('dış adresleri ve login döngüsünü reddeder', () {
      for (final target in [
        null,
        '',
        'admin',
        'https://example.com',
        '//example.com',
        r'/\example.com',
        '/login',
        '/login?from=%2Fadmin',
        '/kayit',
      ]) {
        expect(safeRedirectTarget(target), '/dashboard', reason: '$target');
      }
    });
  });
}
