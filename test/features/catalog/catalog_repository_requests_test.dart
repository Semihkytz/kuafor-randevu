import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kuafor_app/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Supabase yerine yerel bir HTTP sunucusu: gerçek istemcinin gönderdiği
/// istekleri doğrular. RLS ve SQL burada sınanmaz.
void main() {
  late HttpServer server;
  late SupabaseClient client;
  late List<({Uri uri, Object? body})> requests;

  setUp(() async {
    requests = [];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final text = await utf8.decoder.bind(request).join();
      requests.add((
        uri: request.uri,
        body: text.isEmpty ? null : jsonDecode(text),
      ));
      request.response
        ..headers.contentType = ContentType.json
        ..write('[]');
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

  test('müşteri kataloğu salon fonksiyonundan okunur', () async {
    await CatalogRepositoryImpl(client).getCatalogItems('salon-1');

    expect(requests.single.uri.path, '/rest/v1/rpc/get_salon_catalog');
    expect(requests.single.body, {'p_salon_id': 'salon-1'});
  });
}
