import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kuafor_app/features/appointment/data/datasources/appointment_datasource.dart';
import 'package:kuafor_app/features/salon/data/repositories/salon_repository_impl.dart';
import 'package:kuafor_app/features/salon/domain/entities/salon_entity.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Supabase yerine yerel bir HTTP sunucusu: gerçek istemcinin gönderdiği
/// istekleri doğrular. RLS ve SQL burada sınanmaz.
void main() {
  late HttpServer server;
  late SupabaseClient client;
  late List<({String path, Object? body})> requests;
  late Object reply;

  setUp(() async {
    requests = [];
    reply = <Object>[];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final text = await utf8.decoder.bind(request).join();
      requests.add((
        path: request.uri.path,
        body: text.isEmpty ? null : jsonDecode(text),
      ));
      request.response
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(reply));
      await request.response.close();
    });
    client = SupabaseClient(
      'http://${server.address.host}:${server.port}',
      'test-key',
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
    );
  });

  tearDown(() async {
    await client.dispose();
    await server.close(force: true);
  });

  test('arama konum ve metni sunucuya gönderir, yanıtı okur', () async {
    reply = [
      {
        'id': 'a', 'slug': 'usta', 'name': 'Usta Berber',
        'city': 'İstanbul', 'district': null, 'address': null,
        'phone': null, 'latitude': 41, 'longitude': 29.5,
        'distance_km': 3,
        'next_free_at': '2030-01-07T11:30:00+00:00',
        'free_slots_today': 4,
        'min_price': '150.00',
      },
    ];

    final salons = await SalonRepositoryImpl(client).findSalons(
      near: const GeoPoint(41.0, 29.0),
      search: '  kadıköy ',
    );

    expect(requests.single.path, '/rest/v1/rpc/find_available_salons');
    expect(requests.single.body, {
      'p_latitude': 41.0,
      'p_longitude': 29.0,
      'p_search': 'kadıköy',
      'p_days': 3,
    });
    final salon = salons.single;
    expect(salon.location, const GeoPoint(41, 29.5));
    expect(salon.distanceKm, 3);
    expect(salon.area, 'İstanbul');
    // UTC gelir, yerel saate çevrilir.
    expect(salon.nextFreeAt!.isUtc, isFalse);
    expect(salon.nextFreeAt, DateTime.utc(2030, 1, 7, 11, 30).toLocal());
    expect(salon.freeSlotsToday, 4);
    expect(salon.minPrice, 150);
  });

  test('boş saat bilgisi yoksa boş kalır', () async {
    reply = [
      {
        'id': 'a', 'slug': 'usta', 'name': 'Usta Berber',
        'latitude': null, 'longitude': null, 'distance_km': null,
        'next_free_at': null, 'free_slots_today': 0, 'min_price': 90,
      },
    ];

    final salon = (await SalonRepositoryImpl(client).findSalons()).single;

    expect(salon.nextFreeAt, isNull);
    expect(salon.freeSlotsToday, 0);
    expect(salon.minPrice, 90);
    // Alan yoksa (get_salon) randevuya açık sayılır.
    expect(salon.bookingEnabled, isTrue);
    expect(salon.fromDirectory, isFalse);
  });

  test('rehber salonunu tanır', () async {
    reply = [
      {
        'id': 'r', 'slug': 'osm-n1', 'name': 'Rehber',
        'source': 'osm', 'booking_enabled': false,
        'opening_hours': 'Mo-Sa 09:00-20:00',
      },
    ];

    final salon = (await SalonRepositoryImpl(client).findSalons()).single;

    expect(salon.bookingEnabled, isFalse);
    expect(salon.fromDirectory, isTrue);
    expect(salon.openingHours, 'Mo-Sa 09:00-20:00');
  });

  test('konum ve metin yoksa boş gönderilir', () async {
    await SalonRepositoryImpl(client).findSalons(search: ' ');

    expect(requests.single.body, {
      'p_latitude': null, 'p_longitude': null, 'p_search': null, 'p_days': 3,
    });
  });

  test('olmayan salon null döner', () async {
    expect(await SalonRepositoryImpl(client).getSalon('yok'), isNull);
    expect(requests.single.path, '/rest/v1/rpc/get_salon');
    expect(requests.single.body, {'p_slug': 'yok'});
  });

  test('molalar sunucu fonksiyonundan okunur', () async {
    reply = [
      {'start_time': '13:00:00', 'end_time': '13:30:00'},
    ];

    final ranges = await SupabaseAppointmentDataSource(client)
        .getBreakRanges(staffId: 'p', date: DateTime(2030, 1, 7));

    expect(requests.single.path, '/rest/v1/rpc/get_staff_breaks');
    expect(requests.single.body, {'p_staff_id': 'p', 'p_date': '2030-01-07'});
    expect(ranges.single.start, DateTime(2030, 1, 7, 13));
    expect(ranges.single.end, DateTime(2030, 1, 7, 13, 30));
  });
}
