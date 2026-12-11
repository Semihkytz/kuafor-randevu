import 'package:flutter_test/flutter_test.dart';
import 'package:kuafor_app/core/router/salon_paths.dart';
import 'package:kuafor_app/core/utils/locale_setup.dart';
import 'package:kuafor_app/features/salon/domain/entities/salon_entity.dart';
import 'package:kuafor_app/features/salon/domain/services/salon_availability.dart';

void main() {
  setUpAll(initLocales);

  // Pazartesi 7 Ocak 2030, 10:00
  final now = DateTime(2030, 1, 7, 10);

  SalonEntity salon(
    String id, {
    double? km,
    DateTime? next,
    double? price,
    GeoPoint? location,
    String? address,
  }) =>
      SalonEntity(
        id: id, slug: id, name: 'Salon $id', distanceKm: km,
        nextFreeAt: next, minPrice: price, location: location,
        address: address, district: 'Kadıköy', city: 'İstanbul',
      );

  group('ilk boş saat metni', () {
    test('bugün, yarın, sonraki günler ve boş yok', () {
      String? label(DateTime? next) =>
          SalonAvailability.nextFreeLabel(salon('a', next: next), now);

      expect(label(DateTime(2030, 1, 7, 14, 30)), 'Bugün 14:30');
      expect(label(DateTime(2030, 1, 8, 9)), 'Yarın 09:00');
      expect(label(DateTime(2030, 1, 9, 9, 30)), 'Çar 09:30');
      expect(label(null), isNull);
    });

    test('bir saat içindeki boşluk "hemen" sayılır', () {
      bool soon(DateTime? next) =>
          SalonAvailability.isSoon(salon('a', next: next), now);

      expect(soon(DateTime(2030, 1, 7, 10, 30)), isTrue);
      expect(soon(DateTime(2030, 1, 7, 11)), isTrue);
      expect(soon(DateTime(2030, 1, 7, 11, 30)), isFalse);
      expect(soon(null), isFalse);
    });
  });

  group('sıralama ve süzme', () {
    final near = salon('yakin', km: 0.5, next: DateTime(2030, 1, 8, 9));
    final soonest = salon('erken', km: 3, next: DateTime(2030, 1, 7, 10, 30));
    final full = salon('dolu', km: 1);
    final sameTimeFar =
        salon('uzak', km: 8, next: DateTime(2030, 1, 7, 10, 30));
    // Sunucu sırası: uzaklık.
    final server = [near, full, soonest, sameTimeFar];

    test('en yakın: sunucu sırası korunur', () {
      expect(
        SalonAvailability.arrange(server,
            sort: SalonSort.nearest, onlyToday: false, now: now),
        server,
      );
    });

    test('en erken boş: saate, eşitse yakınlığa göre; boşu olmayan sonda', () {
      expect(
        SalonAvailability.arrange(server,
            sort: SalonSort.soonest, onlyToday: false, now: now),
        [soonest, sameTimeFar, near, full],
      );
    });

    test('bugün boş: yarına kalanlar ve dolular çıkar', () {
      expect(
        SalonAvailability.arrange(server,
            sort: SalonSort.nearest, onlyToday: true, now: now),
        [soonest, sameTimeFar],
      );
    });

    test('konum yokken adresi bilinen ve adı harfle başlayan önce', () {
      SalonEntity rehber(String name, {String? city}) => SalonEntity(
            id: name, slug: name, name: name, city: city,
            bookingEnabled: false, fromDirectory: true,
          );
      final numara = rehber('06 Kuaför');
      final rakamSehirli = rehber('11F Berber', city: 'Adana');
      final sehirsiz = rehber('Ayna Kuaför');
      final tam = rehber('Berber Ali', city: 'İstanbul');
      // Sunucu sırası: ada göre.
      final byName = [numara, rakamSehirli, sehirsiz, tam];

      expect(
        SalonAvailability.arrange(byName,
            sort: SalonSort.nearest, onlyToday: false, now: now),
        [tam, rakamSehirli, sehirsiz, numara],
      );
    });
  });

  group('rehber salonları', () {
    final joined = salon('katilan', km: 5, next: DateTime(2030, 1, 7, 15));
    const directory = SalonEntity(
      id: 'r', slug: 'osm-n1', name: 'Rehber', distanceKm: 0.1,
      bookingEnabled: false, fromDirectory: true,
      phone: '+90 (212) 555-12 34', openingHours: 'Mo-Sa 09:00-20:00; Su off',
    );

    test('katılan salon her iki sıralamada da önce gelir', () {
      for (final sort in SalonSort.values) {
        expect(
          SalonAvailability.arrange([directory, joined],
              sort: sort, onlyToday: false, now: now),
          [joined, directory],
        );
      }
    });

    test('çalışma saati Türkçe yazılır', () {
      expect(SalonAvailability.openingHoursLabel(directory),
          'Pzt-Cmt 09:00-20:00; Paz kapalı');
      expect(
          SalonAvailability.openingHoursLabel(
              const SalonEntity(id: 'a', slug: 'a', name: 'a',
                  openingHours: '24/7')),
          '7/24 açık');
      expect(SalonAvailability.openingHoursLabel(joined), isNull);
    });

    test('arama adresi yalnızca rakam ve + içerir', () {
      expect(SalonAvailability.phoneUri(directory).toString(),
          'tel:+902125551234');
      expect(SalonAvailability.phoneUri(salon('a')), isNull);
    });
  });

  test('yol süresi: 2 km\'ye kadar yürüyerek, sonra arabayla', () {
    String? travel(double? km) => SalonAvailability.travelLabel(salon('a', km: km));

    expect(travel(null), isNull);
    expect(travel(0.01), 'Yürüyerek 1 dk');
    expect(travel(0.5), 'Yürüyerek 6 dk');
    expect(travel(2), 'Yürüyerek 24 dk');
    expect(travel(5), 'Arabayla ~12 dk');
  });

  test('fiyat metni', () {
    expect(SalonAvailability.priceLabel(salon('a')), isNull);
    expect(SalonAvailability.priceLabel(salon('a', price: 150)), 'En ucuz ₺150');
    expect(SalonAvailability.priceLabel(salon('a', price: 99.5)),
        'En ucuz ₺99,50');
  });

  group('yol tarifi adresi', () {
    test('konum varsa koordinatla', () {
      final uri = SalonAvailability.directionsUri(
          salon('a', location: const GeoPoint(40.99, 29.03)))!;
      expect(uri.host, 'www.google.com');
      expect(uri.queryParameters['api'], '1');
      expect(uri.queryParameters['destination'], '40.99,29.03');
    });

    test('konum yoksa adresle; adres de yoksa yok', () {
      final uri = SalonAvailability.directionsUri(
          salon('a', address: 'Moda Cd. 1'))!;
      expect(uri.queryParameters['destination'],
          'Salon a, Moda Cd. 1, Kadıköy, İstanbul');
      expect(SalonAvailability.directionsUri(salon('a')), isNull);
    });
  });

  group('randevu adresindeki tarih', () {
    final today = DateTime(2030, 1, 7, 18);

    test('yazılır ve okunur', () {
      final uri = Uri.parse(bookingPath('usta', date: DateTime(2030, 1, 8, 9)));
      expect(uri.path, '/s/usta/book');
      expect(uri.queryParameters['tarih'], '2030-01-08');
      expect(parseBookingDate('2030-01-08', today: today), DateTime(2030, 1, 8));
      expect(parseBookingDate('2030-01-07', today: today), DateTime(2030, 1, 7));
    });

    test('geçmiş, takvim dışı ve bozuk tarih yok sayılır', () {
      expect(parseBookingDate(null, today: today), isNull);
      expect(parseBookingDate('2030-01-06', today: today), isNull);
      expect(parseBookingDate('2030-03-09', today: today), isNull);
      expect(parseBookingDate('2030-02-31', today: today), isNull);
      expect(parseBookingDate('yarın', today: today), isNull);
    });
  });
}
