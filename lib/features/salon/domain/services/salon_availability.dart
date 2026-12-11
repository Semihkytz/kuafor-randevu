import 'package:intl/intl.dart';
import '../entities/salon_entity.dart';

/// Liste sıralaması.
enum SalonSort {
  /// En yakın önce (konum yoksa sunucunun ad sırası).
  nearest,

  /// İlk boş saati en erken olan önce; eşitse yakın olan.
  soonest,
}

/// Berber listesinin sıralama, süzme ve "ilk boş saat" metinleri.
/// Saf Dart; [now] test için verilebilir.
abstract final class SalonAvailability {
  /// Bu kadar dakika içinde boş saati olan salon "hemen" sayılır.
  static const soonMinutes = 60;

  /// Sunucunun baktığı gün sayısı (`find_available_salons` → `p_days`).
  static const searchDays = 3;

  static List<SalonEntity> arrange(
    List<SalonEntity> salons, {
    required SalonSort sort,
    required bool onlyToday,
    required DateTime now,
  }) {
    final result = [
      for (final salon in salons)
        if (!onlyToday || isFreeToday(salon, now)) salon,
    ];
    // Sabit sıralama: eşitlikte sunucunun (uzaklık) sırası korunur.
    final order = {for (var i = 0; i < result.length; i++) result[i]: i};
    result.sort((a, b) {
      // Online randevu alınan (katılan) salonlar her zaman önce.
      if (a.bookingEnabled != b.bookingEnabled) {
        return a.bookingEnabled ? -1 : 1;
      }
      if (sort == SalonSort.soonest) {
        final byTime = _compareNullableLast(a.nextFreeAt, b.nextFreeAt);
        if (byTime != 0) return byTime;
        final byDistance = _compareNullableLast(a.distanceKm, b.distanceKm);
        if (byDistance != 0) return byDistance;
      }
      // Konum yokken sunucu ada göre sıralar; "06 Kuaför", "123" gibi
      // adresi bilinmeyen kayıtlar başa çıkmasın: adresi bilinen ve adı
      // harfle başlayan salonlar önce.
      if (a.distanceKm == null && b.distanceKm == null) {
        final byInfo = _detailRank(a).compareTo(_detailRank(b));
        if (byInfo != 0) return byInfo;
      }
      return order[a]!.compareTo(order[b]!);
    });
    return result;
  }

  static bool isFreeToday(SalonEntity salon, DateTime now) {
    final next = salon.nextFreeAt;
    return next != null && _sameDay(next, now);
  }

  /// İlk boş saat [soonMinutes] dakika içinde mi.
  static bool isSoon(SalonEntity salon, DateTime now) {
    final next = salon.nextFreeAt;
    return next != null &&
        next.difference(now).inMinutes <= soonMinutes;
  }

  /// "Bugün 14:30", "Yarın 10:00", "Cum 09:30"; boş saat yoksa null.
  static String? nextFreeLabel(SalonEntity salon, DateTime now) {
    final next = salon.nextFreeAt;
    if (next == null) return null;
    final time = DateFormat('HH:mm').format(next);
    if (_sameDay(next, now)) return 'Bugün $time';
    if (_sameDay(next, now.add(const Duration(days: 1)))) return 'Yarın $time';
    return '${DateFormat('EEE', 'tr_TR').format(next)} $time';
  }

  /// Kuş uçuşu uzaklıktan kaba yol süresi: 2 km'ye kadar yürüyerek
  /// (5 km/sa), üstü arabayla (şehir içi ~25 km/sa).
  static String? travelLabel(SalonEntity salon) {
    final km = salon.distanceKm;
    if (km == null) return null;
    if (km <= 2) {
      final minutes = (km * 12).ceil().clamp(1, 24);
      return 'Yürüyerek $minutes dk';
    }
    final minutes = (km * 2.4).ceil();
    return 'Arabayla ~$minutes dk';
  }

  /// "En ucuz ₺150"; fiyat yoksa null.
  static String? priceLabel(SalonEntity salon) {
    final price = salon.minPrice;
    if (price == null) return null;
    final text = price == price.roundToDouble()
        ? price.toStringAsFixed(0)
        : price.toStringAsFixed(2).replaceAll('.', ',');
    return 'En ucuz ₺$text';
  }

  /// Haritada yol tarifi adresi (Google Haritalar; telefonda uygulaması
  /// açılır). Konum yoksa adresle arar; ikisi de yoksa null.
  static Uri? directionsUri(SalonEntity salon) {
    final location = salon.location;
    final String destination;
    if (location != null) {
      destination = '${location.latitude},${location.longitude}';
    } else if (salon.address?.trim().isNotEmpty ?? false) {
      destination = [salon.name, salon.address!, salon.area]
          .where((part) => part.trim().isNotEmpty)
          .join(', ');
    } else {
      return null;
    }
    return Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': destination,
    });
  }

  /// OpenStreetMap çalışma saatini Türkçeleştirir:
  /// "Mo-Sa 09:00-20:00; Su off" → "Pzt-Cmt 09:00-20:00; Paz kapalı".
  /// Boşsa null.
  static String? openingHoursLabel(SalonEntity salon) {
    final text = salon.openingHours?.trim();
    if (text == null || text.isEmpty) return null;
    if (text == '24/7') return '7/24 açık';
    const words = {
      'Mo': 'Pzt', 'Tu': 'Sal', 'We': 'Çar', 'Th': 'Per', 'Fr': 'Cum',
      'Sa': 'Cmt', 'Su': 'Paz', 'PH': 'Resmî tatil', 'off': 'kapalı',
      'closed': 'kapalı',
    };
    return text.replaceAllMapped(
      RegExp(r'\b(Mo|Tu|We|Th|Fr|Sa|Su|PH|off|closed)\b'),
      (m) => words[m[1]]!,
    );
  }

  /// Arama adresi (`tel:`); telefon yoksa null. Boşluk ve tireler atılır.
  static Uri? phoneUri(SalonEntity salon) {
    final digits = salon.phone?.replaceAll(RegExp(r'[^0-9+]'), '');
    if (digits == null || digits.length < 7) return null;
    return Uri(scheme: 'tel', path: digits);
  }

  /// Küçük olan önce: 0 = şehri bilinen ve adı harfle başlayan,
  /// 1 = ikisinden biri eksik, 2 = ikisi de eksik.
  static int _detailRank(SalonEntity salon) {
    final hasArea = salon.city?.trim().isNotEmpty ?? false;
    final startsWithLetter =
        !RegExp(r'^[0-9\W_]').hasMatch(salon.name.trim());
    return (hasArea ? 0 : 1) + (startsWithLetter ? 0 : 1);
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static int _compareNullableLast(Comparable? a, Comparable? b) {
    if (a == null && b == null) return 0;
    if (a == null) return 1;
    if (b == null) return -1;
    return a.compareTo(b);
  }
}
