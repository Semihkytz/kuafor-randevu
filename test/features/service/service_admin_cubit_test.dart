import 'package:flutter_test/flutter_test.dart';
import 'package:kuafor_app/core/constants/app_strings.dart';
import 'package:kuafor_app/core/errors/failures.dart';
import 'package:kuafor_app/features/service/domain/entities/service_draft.dart';
import 'package:kuafor_app/features/service/domain/entities/service_entity.dart';
import 'package:kuafor_app/features/service/presentation/bloc/service_admin_cubit.dart';

import 'fake_service_admin_repository.dart';

const _draft = ServiceDraft(
  name: 'Fön',
  price: 75,
  durationMinutes: 20,
  assignedRole: ServiceRole.apprentice,
);

void main() {
  late FakeServiceAdminRepository repo;
  late ServiceAdminCubit cubit;

  Future<void> setUpWith(List<ServiceEntity> services) async {
    repo = FakeServiceAdminRepository(services);
    cubit = ServiceAdminCubit(repo);
    await cubit.load();
  }

  tearDown(() => cubit.close());

  ServiceAdminLoaded loaded() => cubit.state as ServiceAdminLoaded;
  List<String> ids() => loaded().services.map((s) => s.id).toList();

  List<ServiceEntity> three() => [
        service('a', order: 1),
        service('b', order: 2),
        service('c', order: 3),
      ];

  test('pasifler dahil listeyi sırayla yükler', () async {
    await setUpWith([
      service('b', order: 2, isActive: false),
      service('a', order: 1),
    ]);
    expect(ids(), ['a', 'b']);
  });

  test('yükleme hatasını gösterir, tekrar denenebilir', () async {
    repo = FakeServiceAdminRepository(three())
      ..readFailure = const ServerFailure('bağlantı yok');
    cubit = ServiceAdminCubit(repo);

    await cubit.load();
    expect(cubit.state, const ServiceAdminError('bağlantı yok'));

    repo.readFailure = null;
    await cubit.load();
    expect(ids(), ['a', 'b', 'c']);
  });

  test('yeni hizmet listenin sonuna eklenir', () async {
    await setUpWith([service('a', order: 4), service('b', order: 9)]);

    expect(await cubit.create(_draft), isNull);

    expect(repo.writes, ['create 10']);
    expect(loaded().services.last.name, 'Fön');
    expect(loaded().busy, isFalse);
  });

  test('boş listede ilk sıra 1 olur', () async {
    await setUpWith([]);
    await cubit.create(_draft);
    expect(repo.writes, ['create 1']);
  });

  test('düzenleme sırayı ve aktifliği değiştirmez', () async {
    await setUpWith([service('a', order: 3, isActive: false)]);

    expect(await cubit.update('a', _draft), isNull);

    final updated = loaded().services.single;
    expect(updated.name, 'Fön');
    expect(updated.displayOrder, 3);
    expect(updated.isActive, isFalse);
  });

  test('pasife alma ve geri açma listeyi günceller', () async {
    await setUpWith(three());

    await cubit.setActive('b', isActive: false);
    expect(loaded().services[1].isActive, isFalse);

    await cubit.setActive('b', isActive: true);
    expect(loaded().services[1].isActive, isTrue);
  });

  test('taşıma yalnızca sırası değişen satırları yazar', () async {
    await setUpWith(three());

    await cubit.move('c', -1);

    expect(repo.writes, ['order c 2', 'order b 3']);
    expect(ids(), ['a', 'c', 'b']);
  });

  test('aynı sıra numaraları taşıma sırasında düzeltilir', () async {
    await setUpWith([
      service('a', order: 0),
      service('b', order: 0),
      service('c', order: 0),
    ]);

    await cubit.move('a', 1);

    expect(ids(), ['b', 'a', 'c']);
    expect(loaded().services.map((s) => s.displayOrder), [1, 2, 3]);
  });

  test('liste dışına taşıma bir şey yazmaz', () async {
    await setUpWith(three());

    await cubit.move('a', -1);
    await cubit.move('c', 1);
    await cubit.move('yok', 1);

    expect(repo.writes, isEmpty);
  });

  test('yazma hatasında mesaj döner ve liste korunur', () async {
    await setUpWith(three());
    repo.writeFailure = const ServerFailure('yetki yok');

    expect(await cubit.setActive('a', isActive: false), 'yetki yok');

    expect(loaded().message, 'yetki yok');
    expect(loaded().busy, isFalse);
    expect(loaded().services.first.isActive, isTrue);
  });

  test('aynı hata ikinci kez de yayınlanır', () async {
    await setUpWith(three());
    repo.writeFailure = const ServerFailure('yetki yok');
    final messages = <String>[];
    final sub = cubit.stream.listen((state) {
      if (state is ServiceAdminLoaded && state.message != null) {
        messages.add(state.message!);
      }
    });

    await cubit.setActive('a', isActive: false);
    await cubit.setActive('a', isActive: false);
    await Future<void>.delayed(Duration.zero);

    expect(messages, ['yetki yok', 'yetki yok']);
    await sub.cancel();
  });

  test('yarım kalan taşımada veritabanındaki hal gösterilir', () async {
    await setUpWith(three());
    repo
      ..writeFailure = const ServerFailure('koptu')
      ..failAfter = 1;

    expect(await cubit.move('c', -1), 'koptu');

    expect(repo.writes, ['order c 2']);
    expect(
      loaded().services.map((s) => s.displayOrder).toList(),
      [1, 2, 2],
    );
  });

  test('yazma başarılı, yenileme hatalıysa form hata almaz', () async {
    await setUpWith(three());
    repo.readFailure = const ServerFailure('koptu');

    // Hata dönseydi kullanıcı tekrar kaydedip hizmeti iki kez eklerdi.
    expect(await cubit.create(_draft), isNull);

    expect(loaded().message, AppStrings.adminReloadFailed);
    expect(ids(), ['a', 'b', 'c']);
  });

  test('işlem sürerken ikinci yazma başlatılmaz', () async {
    await setUpWith(three());

    final first = cubit.create(_draft);
    final second = await cubit.create(_draft);
    await first;

    expect(second, AppStrings.adminBusy);
    expect(repo.writes, ['create 4']);
  });

  test('işlem sürerken kapanırsa hata vermez', () async {
    await setUpWith(three());

    final pending = cubit.create(_draft);
    await cubit.close();

    await expectLater(pending, completes);
  });
}
