import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kuafor_app/features/salon/data/repositories/owner_salon_repository_impl.dart';
import 'package:kuafor_app/features/salon/domain/entities/owner_salon.dart';
import 'package:kuafor_app/features/salon/domain/entities/salon_entity.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Yerel HTTP sunucusu: gerçek istemcinin gönderdiği istekleri doğrular.
/// (Ekran testleriyle aynı dosyada olamaz: o zaman HTTP sahte olur.)
void main() {
  late HttpServer server;
  late SupabaseClient client;
  late List<({String path, Object? body})> requests;

  setUp(() async {
    requests = [];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final text = await utf8.decoder.bind(request).join();
      requests.add((
        path: request.uri.path,
        body: text.isEmpty ? null : jsonDecode(text),
      ));
      final reply = request.uri.path.endsWith('register_salon')
          ? [
              {'salon_id': 's1', 'slug': 'bay-salon'},
            ]
          : 'pending';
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

  test('kurulum alanları sunucuya gider, boşlar null olur', () async {
    final slug = await OwnerSalonRepositoryImpl(client).register(
      const SalonDraft(
        name: ' Bay Salon ', ownerName: 'Ali', city: 'Erzurum',
        district: ' ', phone: '0507 000 83 32',
        location: GeoPoint(40.54, 41.99),
        workingStart: '9.00', workingEnd: '20:00',
      ),
    );

    expect(slug, 'bay-salon');
    expect(requests.single.path, '/rest/v1/rpc/register_salon');
    expect(requests.single.body, {
      'p_salon_name': 'Bay Salon',
      'p_owner_name': 'Ali',
      'p_city': 'Erzurum',
      'p_district': null,
      'p_address': null,
      'p_phone': '0507 000 83 32',
      'p_latitude': 40.54,
      'p_longitude': 41.99,
      'p_working_start': '09:00',
      'p_working_end': '20:00',
    });
  });

  test('yayın başvurusu', () async {
    final status = await OwnerSalonRepositoryImpl(client).requestPublish();
    expect(requests.single.path, '/rest/v1/rpc/request_salon_publish');
    expect(status, SalonPublishStatus.pending);
  });

  test('oturum yokken kendi salonu sorgulanmaz', () async {
    expect(await OwnerSalonRepositoryImpl(client).getMySalon(), isNull);
    expect(requests, isEmpty);
  });
}
