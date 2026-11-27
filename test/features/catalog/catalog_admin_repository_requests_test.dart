import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kuafor_app/core/constants/app_strings.dart';
import 'package:kuafor_app/core/errors/failures.dart';
import 'package:kuafor_app/features/catalog/data/repositories/catalog_admin_repository_impl.dart';
import 'package:kuafor_app/features/catalog/domain/entities/catalog_item_draft.dart';
import 'package:kuafor_app/features/catalog/domain/entities/catalog_item_entity.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

typedef _Request = ({String method, Uri uri, Object? body});
typedef _Reply = ({int status, Object? body});

/// Supabase yerine yerel bir HTTP sunucusu: gerçek istemcinin gönderdiği
/// istekleri doğrular. RLS ve SQL burada sınanmaz.
void main() {
  late HttpServer server;
  late SupabaseClient client;
  late CatalogAdminRepositoryImpl repo;
  late List<_Request> requests;

  /// Sırayla verilen cevaplar; bitince boş liste.
  late List<_Reply> replies;

  setUp(() async {
    requests = [];
    replies = [];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final text = await utf8.decoder.bind(request).join();
      requests.add((
        method: request.method,
        uri: request.uri,
        body: text.isEmpty ? null : jsonDecode(text),
      ));
      final reply = replies.isEmpty
          ? (status: 200, body: <Object>[])
          : replies.removeAt(0);
      request.response
        ..statusCode = reply.status
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(reply.body));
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
    repo = CatalogAdminRepositoryImpl(client);
  });

  tearDown(() async {
    await client.dispose();
    await server.close(force: true);
  });

  void reply(Object? body, {int status = 200}) =>
      replies.add((status: status, body: body));

  String publicUrl(String path) =>
      'http://${server.address.host}:${server.port}'
      '/storage/v1/object/public/catalog-images/$path';

  const ok = [
    {'id': 'x'},
  ];

  const draft = CatalogItemDraft(
    category: CatalogCategory.beard,
    title: 'Sakal',
    price: 80,
  );

  const fields = {
    'category': 'beard',
    'title': 'Sakal',
    'description': null,
    'image_url': null,
    'price': 80.0,
  };

  test('panel listesi gizliler dahil, küçük sıra numarası önce', () async {
    await repo.getAllItems();

    final query = requests.single.uri.queryParameters;
    expect(query.containsKey('is_visible'), isFalse);
    expect(query['order'], startsWith('display_order.asc'));
    expect(query['order'], contains('created_at.asc'));
  });

  test('ekleme id göndermez', () async {
    reply(ok, status: 201);

    await repo.createItem(draft, displayOrder: 3);

    expect(requests.single.method, 'POST');
    expect(requests.single.body, {...fields, 'display_order': 3});
  });

  test('düzenleme sırayı yalnızca verilirse yazar', () async {
    reply(ok);
    reply(ok);
    reply(ok);

    await repo.updateItem('x', draft);
    await repo.updateItem('x', draft, displayOrder: 5);
    await repo.setVisible('x', isVisible: false);

    expect(requests.map((r) => r.method), ['PATCH', 'PATCH', 'PATCH']);
    expect(
      requests.map((r) => r.uri.queryParameters['id']),
      everyElement('eq.x'),
    );
    expect(requests.map((r) => r.body), [
      fields,
      {...fields, 'display_order': 5},
      {'is_visible': false},
    ]);
  });

  test('0 satır değiştiren yazma hata verir', () async {
    await expectLater(
      repo.setVisible('x', isVisible: false),
      throwsA(const ServerFailure(AppStrings.adminWriteRejected)),
    );
  });

  test('reddedilen silmede görsele dokunulmaz', () async {
    await expectLater(
      repo.deleteItem('x'),
      throwsA(const ServerFailure(AppStrings.adminWriteRejected)),
    );

    expect(requests, hasLength(1));
  });

  test('silme kayıttan sonra kullanılmayan dosyayı da siler', () async {
    reply([
      {'image_url': publicUrl('fade/yeni%20kesim.jpg')},
    ]);
    reply([
      {'image_url': publicUrl('baska.jpg')},
    ]);
    reply([
      {'name': 'fade/yeni kesim.jpg'},
    ]);

    expect(await repo.deleteItem('x'), isTrue);

    expect(requests.map((r) => r.method), ['DELETE', 'GET', 'DELETE']);
    expect(requests[0].uri.path, '/rest/v1/catalog_items');
    expect(requests[0].uri.queryParameters['id'], 'eq.x');
    expect(requests[1].uri.queryParameters['image_url'], 'not.is.null');
    expect(requests[2].uri.path, '/storage/v1/object/catalog-images');
    expect(requests[2].body, {
      'prefixes': ['fade/yeni kesim.jpg'],
    });
  });

  test('başka kayıt aynı dosyayı kullanıyorsa dosya kalır', () async {
    reply([
      {'image_url': publicUrl('ortak.jpg')},
    ]);
    reply([
      {'image_url': '${publicUrl('ortak.jpg')}?v=2'},
    ]);

    expect(await repo.deleteItem('x'), isTrue);

    expect(requests.map((r) => r.method), ['DELETE', 'GET']);
  });

  test('görselsiz, dış adresli veya başka bucket: Storage çağrılmaz',
      () async {
    final urls = [
      null,
      'https://example.com/storage/v1/object/public/catalog-images/a.jpg',
      publicUrl('a.jpg').replaceFirst('catalog-images', 'avatars'),
      publicUrl(''),
    ];

    for (final url in urls) {
      requests.clear();
      reply([
        {'image_url': url},
      ]);

      expect(await repo.deleteItem('x'), isTrue, reason: '$url');
      expect(requests, hasLength(1), reason: '$url');
    }
  });

  test('Storage hiçbir dosya silmezse bildirir', () async {
    reply([
      {'image_url': publicUrl('a.jpg')},
    ]);

    expect(await repo.deleteItem('x'), isFalse);
  });

  test('kayıt silindikten sonraki hata fırlatılmaz, bildirilir', () async {
    reply([
      {'image_url': publicUrl('a.jpg')},
    ]);
    reply(<Object>[]);
    reply({'message': 'hata', 'error': 'hata'}, status: 400);

    expect(await repo.deleteItem('x'), isFalse);
  });
}
