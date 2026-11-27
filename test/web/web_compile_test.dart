@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:kuafor_app/features/salon/data/location/location_service.dart';
import 'package:kuafor_app/features/salon/domain/services/i_location_service.dart';
import 'package:kuafor_app/main.dart';

/// `flutter test --platform chrome test/web` ile çalışır: uygulamanın ve
/// yalnızca tarayıcıda derlenen konum servisinin web'de derlendiğini
/// doğrular. Konum izni istemez.
void main() {
  test('uygulama ve tarayıcı konum servisi web için derlenir', () {
    expect(createLocationService(), isA<ILocationService>());
    expect(const KuaforApp(), isNotNull);
  });
}
