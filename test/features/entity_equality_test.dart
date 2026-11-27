import 'package:flutter_test/flutter_test.dart';
import 'package:kuafor_app/features/catalog/domain/entities/catalog_item_entity.dart';
import 'package:kuafor_app/features/service/domain/entities/service_entity.dart';
import 'package:kuafor_app/features/staff/domain/entities/staff_entity.dart';

/// Bloc, eşit durumu tekrar yayınlamaz. Panelde düzenlenebilen her alan
/// eşitliğe girmezse ekran yenilenmez.
void main() {
  test('ServiceEntity: her alan değişikliği eşitliği bozar', () {
    ServiceEntity build({
      String name = 'Kesim',
      String? description = 'a',
      double price = 100,
      int duration = 45,
      ServiceRole role = ServiceRole.both,
      int? apprentice = 15,
      bool isActive = true,
      int order = 1,
    }) => ServiceEntity(
      id: 's1',
      name: name,
      description: description,
      price: price,
      durationMinutes: duration,
      assignedRole: role,
      apprenticeDurationMinutes: apprentice,
      isActive: isActive,
      displayOrder: order,
    );

    expect(build(), build());
    for (final changed in [
      build(name: 'Fön'),
      build(description: 'b'),
      build(price: 120),
      build(duration: 50),
      build(role: ServiceRole.master),
      build(apprentice: 20),
      build(isActive: false),
      build(order: 2),
    ]) {
      expect(changed, isNot(build()));
    }
  });

  test('CatalogItemEntity: her alan değişikliği eşitliği bozar', () {
    CatalogItemEntity build({
      CatalogCategory category = CatalogCategory.fade,
      String title = 'Low Fade',
      String? description = 'a',
      String? imageUrl = 'x.jpg',
      double? price = 100,
      bool isVisible = true,
      int order = 1,
    }) => CatalogItemEntity(
      id: 'c1',
      category: category,
      title: title,
      description: description,
      imageUrl: imageUrl,
      price: price,
      isVisible: isVisible,
      displayOrder: order,
    );

    expect(build(), build());
    for (final changed in [
      build(category: CatalogCategory.beard),
      build(title: 'Mid Fade'),
      build(description: 'b'),
      build(imageUrl: 'y.jpg'),
      build(price: null),
      build(isVisible: false),
      build(order: 2),
    ]) {
      expect(changed, isNot(build()));
    }
  });

  test('StaffEntity: her alan değişikliği eşitliği bozar', () {
    StaffEntity build({
      String name = 'Ali',
      StaffRole role = StaffRole.master,
      String? phone = '1',
      String? avatarUrl = 'a.jpg',
      String start = '09:00',
      String end = '20:00',
      bool isActive = true,
    }) => StaffEntity(
      id: 'p1',
      name: name,
      role: role,
      phone: phone,
      avatarUrl: avatarUrl,
      workingStart: start,
      workingEnd: end,
      isActive: isActive,
    );

    expect(build(), build());
    for (final changed in [
      build(name: 'Veli'),
      build(role: StaffRole.apprentice),
      build(phone: '2'),
      build(avatarUrl: 'b.jpg'),
      build(start: '10:00'),
      build(end: '19:00'),
      build(isActive: false),
    ]) {
      expect(changed, isNot(build()));
    }
  });
}
