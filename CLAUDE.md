# Kuaför — Uygulama Geliştirici

Butik kuaför/berber salonları için Flutter (web + mobil) + Supabase randevu, personel ve
koltuk başı katalog uygulaması. Ayrıntılar `README.md` içinde.

## Mimari
- Clean Architecture, feature-first: `lib/core`, `lib/features/<özellik>/{data,domain,presentation}`.
- State: flutter_bloc · Navigasyon: go_router (`lib/core/router/app_router.dart`) · DI: get_it.
- Veritabanı şeması ve RLS: `supabase/migrations/` (sırayla 001 → 013; rehber verisi `supabase/import/`). Şema değişikliği yeni bir
  numaralı migration dosyasıdır; eski migration'lar düzenlenmez.

## Güvenlik kuralları (gevşetme)
- Personel girişi Supabase Auth; yetki veritabanında `is_staff()` (`staff.user_id`) ile kontrol edilir.
- Anonim kullanıcı randevu/segment/blok tablolarına doğrudan erişemez. Müşteri tarafı sadece
  `get_busy_ranges()` ve `book_appointment()` RPC'lerini kullanır. Yeni müşteri işlemi gerekiyorsa
  doğrulama yapan bir `SECURITY DEFINER` fonksiyon yaz; tabloyu `anon`a açma.
- Fiyat, süre gibi değerleri istemciden kabul etme; sunucuda hesapla.
- `.env` istemciye paketlenir: içine sadece Supabase URL ve anon key girer, gizli bilgi girmez.
- Zaman damgalarını sunucuya `toUtc()` ile gönder, okurken `toLocal()` yap.

## Komutlar
- Dosya okumak, listelemek, aramak için **Read / Glob / Grep** kullan; `cat`, `ls`, `cd ... &&`
  zincirleri izinli değildir ve reddedilir (token boşa gider).
- İzinli komutlar tek başına çalıştırılır: `flutter test` (ör. `flutter test test/features`),
  `flutter pub get`, `git status`, `git log --oneline -15`, `git diff`.
- Paket kurma (`npm`, `pip`, yeni Flutter paketi) yok; gerekiyorsa raporda "onay gerekiyor" yaz.
- Test: `flutter test` (hepsi geçmeli; yeni mantık için test ekle).
- `flutter analyze` bu klasörde **çöküyor** (klasör adındaki "ö"). Çalıştırma; analiz gerekiyorsa
  raporda "analiz için klasörü ASCII bir yola kopyalamak gerekiyor" yaz.
- Git: sadece `git status`, `git log`, `git diff` ile oku. **Commit atma**; raporda önerilen commit
  mesajını yaz, commit'i Semih onaylar.

## Durum
Yapılanlar, Semih'in yapması gereken Supabase adımları, bilinen sorunlar ve sıradaki işler:
`C:/Users/semih/Desktop/AsistanOfisi/projeler/kuafor.md`. İşe başlamadan oku. Supabase'de
migration'lar çalıştırılmadan uçtan uca test yapılamaz; bunu raporda belirt.
