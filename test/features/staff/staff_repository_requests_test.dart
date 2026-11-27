import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kuafor_app/core/constants/app_strings.dart';
import 'package:kuafor_app/core/errors/failures.dart';
import 'package:kuafor_app/features/staff/data/repositories/break_admin_repository_impl.dart';
import 'package:kuafor_app/features/staff/data/repositories/staff_admin_repository_impl.dart';
import 'package:kuafor_app/features/staff/data/repositories/staff_repository_impl.dart';
import 'package:kuafor_app/features/staff/domain/entities/break_draft.dart';
import 'package:kuafor_app/features/staff/domain/entities/staff_draft.dart';
import 'package:kuafor_app/features/staff/domain/entities/staff_entity.dart';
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

  const ok = [
    {'id': 'x'},
  ];

  const draft = StaffDraft(
    name: 'Ali',
    role: StaffRole.apprentice,
    workingStart: '10:00',
    workingEnd: '18:30',
  );

  const fields = {
    'name': 'Ali',
    'role': 'apprentice',
    'phone': null,
    'working_start': '10:00',
    'working_end': '18:30',
  };

  test('randevu personeli salon fonksiyonundan okunur', () async {
    // Sıra (en eski kayıt önce) sunucudadır: 008_salons.sql.
    await StaffRepositoryImpl(client).getActiveStaff('salon-1');

    expect(requests.single.uri.path, '/rest/v1/rpc/get_salon_staff');
    expect(requests.single.body, {'p_salon_id': 'salon-1'});
  });

  test('panel listesi: pasifler ve telefon dahil, aynı sırayla', () async {
    reply = [
      {
        'id': 'p1',
        'name': 'Ali',
        'role': 'master',
        'phone': '0555',
        'avatar_url': null,
        'working_start': '09:00:00',
        'working_end': '20:00:00',
        'is_active': false,
      },
    ];

    final staff = await StaffAdminRepositoryImpl(client).getAllStaff();

    final query = requests.single.uri.queryParameters;
    expect(query.containsKey('is_active'), isFalse);
    expect(query['select'], contains('phone'));
    expect(query['select'], isNot(contains('user_id')));
    expect(query['order'], startsWith('created_at.asc'));
    expect(query['order'], contains('id.asc'));
    expect(staff.single.phone, '0555');
    expect(staff.single.isActive, isFalse);
  });

  test('ekleme id ve yetki sütunu göndermez', () async {
    status = 201;
    reply = ok;

    await StaffAdminRepositoryImpl(client).createStaff(draft);

    expect(requests.single.method, 'POST');
    expect(requests.single.body, fields);
  });

  test('düzenleme ve aktiflik tek satırı günceller', () async {
    reply = ok;
    final repo = StaffAdminRepositoryImpl(client);

    await repo.updateStaff('x', draft);
    await repo.setActive('x', isActive: false);

    expect(requests.map((r) => r.method), ['PATCH', 'PATCH']);
    expect(requests.map((r) => r.uri.queryParameters['id']),
        ['eq.x', 'eq.x']);
    expect(requests.map((r) => r.body), [
      fields,
      {'is_active': false},
    ]);
  });

  test('0 satır değiştiren yazma ve son yönetici kuralı hata verir', () async {
    final repo = StaffAdminRepositoryImpl(client);

    await expectLater(
      repo.setActive('x', isActive: false),
      throwsA(const ServerFailure(AppStrings.adminWriteRejected)),
    );

    status = 400;
    reply = {'code': 'P0001', 'message': 'Son aktif yönetici pasife alınamaz'};
    await expectLater(
      repo.setActive('x', isActive: false),
      throwsA(const ServerFailure('Son aktif yönetici pasife alınamaz')),
    );
  });

  test('ileri randevular tekil sayılır; iptal ve tamamlanan sorulmaz',
      () async {
    reply = [
      {'appointment_id': 'a'},
      {'appointment_id': 'a'},
      {'appointment_id': 'b'},
    ];

    final count = await StaffAdminRepositoryImpl(client)
        .countUpcomingAppointments('p1');

    expect(count, 2);
    final uri = requests.single.uri;
    expect(uri.path, '/rest/v1/appointment_segments');
    expect(uri.queryParameters['staff_id'], 'eq.p1');
    expect(uri.queryParameters['starts_at'], startsWith('gte.'));
    expect(uri.queryParameters['starts_at'], endsWith('Z'));
    expect(uri.queryParameters['select'], contains('appointments!inner'));
    final statuses = uri.queryParameters['appointments.status']!;
    expect(statuses, contains('pending'));
    expect(statuses, contains('confirmed'));
    expect(statuses, isNot(contains('cancelled')));
  });

  test('molalar personele göre okunur', () async {
    reply = [
      {
        'id': 'm1',
        'staff_id': 'p1',
        'break_date': '2030-01-07',
        'day_of_week': null,
        'start_time': '13:00:00',
        'end_time': '13:30:00',
        'label': 'Öğle',
      },
    ];

    final breaks = await BreakAdminRepositoryImpl(client).getBreaks('p1');

    expect(requests.single.uri.queryParameters['staff_id'], 'eq.p1');
    expect(breaks.single.date, DateTime(2030, 1, 7));
    expect(breaks.single.isWeekly, isFalse);
    expect(breaks.single.startTime, '13:00');
  });

  test('mola yazarken iki tür alanı da gönderilir', () async {
    reply = ok;
    final repo = BreakAdminRepositoryImpl(client);

    await repo.createBreak(
      'p1',
      const BreakDraft(
        dayOfWeek: 3, startTime: '13:00', endTime: '13:30', label: 'Mola',
      ),
    );
    await repo.updateBreak(
      'm1',
      BreakDraft(
        date: DateTime(2030, 1, 7),
        startTime: '09:00', endTime: '20:00', label: 'İzin',
      ),
    );

    expect(requests[0].body, {
      'staff_id': 'p1',
      'day_of_week': 3,
      'break_date': null,
      'start_time': '13:00',
      'end_time': '13:30',
      'label': 'Mola',
    });
    expect(requests[1].uri.queryParameters['id'], 'eq.m1');
    expect(requests[1].body, {
      'day_of_week': null,
      'break_date': '2030-01-07',
      'start_time': '09:00',
      'end_time': '20:00',
      'label': 'İzin',
    });
  });

  test('mola silme tek satırı siler; 0 satır hata verir', () async {
    final repo = BreakAdminRepositoryImpl(client);
    reply = ok;

    await repo.deleteBreak('m1');

    expect(requests.single.method, 'DELETE');
    expect(requests.single.uri.queryParameters['id'], 'eq.m1');

    reply = <Object>[];
    await expectLater(
      repo.deleteBreak('m1'),
      throwsA(const ServerFailure(AppStrings.adminWriteRejected)),
    );
  });
}
