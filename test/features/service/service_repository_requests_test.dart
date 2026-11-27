import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kuafor_app/core/constants/app_strings.dart';
import 'package:kuafor_app/core/errors/failures.dart';
import 'package:kuafor_app/features/admin/data/repositories/admin_access_repository_impl.dart';
import 'package:kuafor_app/features/service/data/repositories/service_admin_repository_impl.dart';
import 'package:kuafor_app/features/service/data/repositories/service_repository_impl.dart';
import 'package:kuafor_app/features/service/domain/entities/service_draft.dart';
import 'package:kuafor_app/features/service/domain/entities/service_entity.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

typedef _Request = ({String method, Uri uri, Object? body});

/// Supabase yerine yerel bir HTTP sunucusu: gerçek istemcinin gönderdiği
/// istekleri doğrular. RLS ve SQL burada sınanmaz.
void main() {
  late HttpServer server;
  late SupabaseClient client;
  late List<_Request> requests;
  late int status;
  late Object? reply;

  setUp(() async {
    requests = [];
    status = 200;
    reply = <Object>[];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final text = await utf8.decoder.bind(request).join();
      requests.add((
        method: request.method,
        uri: request.uri,
        body: text.isEmpty ? null : jsonDecode(text),
      ));
      request.response
        ..statusCode = status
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

  const draft = ServiceDraft(
    name: 'Kesim',
    price: 150.5,
    durationMinutes: 30,
    assignedRole: ServiceRole.master,
  );

  const fields = {
    'name': 'Kesim',
    'description': null,
    'price': 150.5,
    'duration_minutes': 30,
    'assigned_role': 'master',
    'apprentice_duration_minutes': null,
  };

  test('müşteri listesi salon fonksiyonundan okunur, tablodan değil',
      () async {
    await ServiceRepositoryImpl(client).getServices('salon-1');

    expect(requests.single.uri.path, '/rest/v1/rpc/get_salon_services');
    expect(requests.single.body, {'p_salon_id': 'salon-1'});
  });

  test('panel listesi: pasifler dahil, aynı sırayla', () async {
    await ServiceAdminRepositoryImpl(client).getAllServices();

    final query = requests.single.uri.queryParameters;
    expect(query.containsKey('is_active'), isFalse);
    expect(query['order'], startsWith('display_order.asc'));
  });

  test('ekleme id göndermez', () async {
    status = 201;
    reply = [
      {'id': 'x'},
    ];

    await ServiceAdminRepositoryImpl(client)
        .createService(draft, displayOrder: 4);

    expect(requests.single.method, 'POST');
    expect(requests.single.body, {...fields, 'display_order': 4});
  });

  test('düzenleme tek satırı, sıra ve aktiflik olmadan günceller', () async {
    reply = [
      {'id': 'x'},
    ];

    await ServiceAdminRepositoryImpl(client).updateService('x', draft);

    expect(requests.single.method, 'PATCH');
    expect(requests.single.uri.queryParameters['id'], 'eq.x');
    expect(requests.single.body, fields);
  });

  test('aktiflik ve sıra yalnızca kendi sütununu yazar', () async {
    reply = [
      {'id': 'x'},
    ];
    final repo = ServiceAdminRepositoryImpl(client);

    await repo.setActive('x', isActive: false);
    await repo.setDisplayOrder('x', 7);

    expect(requests.map((r) => r.body), [
      {'is_active': false},
      {'display_order': 7},
    ]);
  });

  test('hiçbir satırı değiştirmeyen yazma hata verir', () async {
    reply = <Object>[]; // RLS: hata yok, 0 satır

    await expectLater(
      ServiceAdminRepositoryImpl(client).setActive('x', isActive: false),
      throwsA(const ServerFailure(AppStrings.adminWriteRejected)),
    );
  });

  test('veritabanı hata kodları anlaşılır mesaja çevrilir', () async {
    final repo = ServiceAdminRepositoryImpl(client);

    status = 403;
    reply = {'code': '42501', 'message': 'row-level security'};
    await expectLater(
      repo.createService(draft, displayOrder: 1),
      throwsA(const ServerFailure(AppStrings.adminWriteRejected)),
    );

    status = 400;
    reply = {'code': '23514', 'message': 'check constraint'};
    await expectLater(
      repo.updateService('x', draft),
      throwsA(const ValidationFailure(AppStrings.adminInvalidData)),
    );
  });

  test('yetki sorgusu is_admin RPC sonucunu döndürür', () async {
    final repo = AdminAccessRepositoryImpl(client);

    reply = true;
    expect(await repo.isAdmin(), isTrue);
    reply = false;
    expect(await repo.isAdmin(), isFalse);

    expect(requests.first.uri.path, '/rest/v1/rpc/is_admin');
  });
}
