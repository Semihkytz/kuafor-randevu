# ✂️ Kuaför — White-Label Randevu & Dijital Katalog Sistemi

Berberler için Flutter + Supabase uygulaması: müşteri en yakın berberi bulup randevu alır; her salon kendi hizmetini, personelini, kataloğunu ve randevularını yönetir. Şu an yalnız web hedefi var (`android/`, `ios/` klasörleri yok).

### 🌐 [Canlı demo: kuafor-an2.pages.dev](https://kuafor-an2.pages.dev)

![Berber Bul ekranı](docs/ekranlar/berber-bul.png)

---

## 🚀 Özellikler

| Modül | Açıklama |
|-------|----------|
| **Berber Bul** | Konuma göre en yakın salonlar (kuş uçuşu) veya ad / il / ilçe araması |
| **Koltuk Başı Katalog** | `/#/s/<salon>?koltuk=1` adresiyle açılan NFC/QR uyumlu galeri |
| **Akıllı Randevu** | Çakışma önleyici slot algoritması (usta + çırak koordinasyonu) |
| **Usta Dashboard** | Günlük akış ekranı, tek dokunuş durum güncelleme, realtime |
| **Personel Girişi** | Supabase Auth (e-posta + şifre), dashboard yönlendirme korumalı |
| **Yönetim Paneli** | Yöneticiye özel; hizmet, personel (mesai), mola ve katalog yönetimi |
| **Supabase Storage** | Katalog görselleri için `catalog-images` bucket |

---

## 🏗️ Mimari

```
Clean Architecture / Feature-First
lib/
├── core/           → constants, theme, supabase, DI, router, errors
├── features/
│   ├── appointment/ → randevu alma akışı + slot algoritması
│   ├── catalog/     → koltuk başı dijital katalog
│   ├── dashboard/   → usta yönetim ekranı
│   ├── service/     → hizmet listesi + panelde hizmet yönetimi
│   ├── staff/       → personel + panelde personel ve mola yönetimi
│   ├── auth/        → personel girişi (Supabase Auth)
│   ├── salon/       → berber bulma, konum, salon sayfası çözümleme
│   └── admin/       → yönetim paneli kabuğu ve yetki kontrolü
└── shared/         → AppButton, AppCard widget'ları
```

---

## ⚡ Hızlı Başlangıç

### 1. Ortam Değişkenlerini Ayarla

```bash
cp .env.example .env
```

`.env` dosyasını düzenle:
```
SUPABASE_URL=https://your-project-ref.supabase.co
SUPABASE_ANON_KEY=your-anon-key-here
```

### 2. Supabase Veritabanını Kur

Supabase Dashboard → SQL Editor'de sırayla çalıştır:

```bash
# 1. Ana şema (tablolar, RLS, indeksler)
supabase/migrations/001_initial_schema.sql

# 2. Storage politikaları
supabase/migrations/002_storage_policies.sql

# 3. RLS sıkılaştırma + randevu RPC'leri
supabase/migrations/003_tighten_rls.sql

# 4. Realtime yayını (dashboard canlı güncelleme)
supabase/migrations/004_realtime_publication.sql

# 5. Admin yetkisi, yazma politikaları, veri kısıtları
supabase/migrations/005_admin.sql

# 6. Randevu doğrulaması (mola, "Dolu", birleşik hizmet) + personel hizmet okuması
supabase/migrations/006_booking_validation.sql

# 7. İptal edilen randevunun saati yeniden alınabilsin
supabase/migrations/007_cancelled_segments.sql

# 8. Çok salon: salonlar, salon bazlı yetki, müşteri fonksiyonları
supabase/migrations/008_salons.sql

# 9-12. İlk boş saat, güvenlik düzeltmeleri, rehber salonları, salonunu ekle
supabase/migrations/009_nearby_availability.sql
supabase/migrations/010_security_hardening.sql
supabase/migrations/011_directory_salons.sql
supabase/migrations/012_salon_onboarding.sql

# 13. Sahte randevu koruması: cep telefonu zorunlu, telefon başına günde 2,
#     aynı salonda tek bekleyen randevu
supabase/migrations/013_booking_abuse_limits.sql

# İsteğe bağlı: OpenStreetMap berber rehberi (veritabanı kendisi indirir)
supabase/import/osm_import.sql
```

Supabase → Authentication: "Allow new users to sign up" açık olmalı (berberler kendi
salonunu ekler). Özel SMTP yoksa "Confirm email" kapalı olmalı; Supabase'in hazır e-posta
servisi yalnızca proje ekibine gönderir. URL Configuration → Site URL: yayındaki adres.

`008`'den sonra `001`–`007`'yi yeniden çalıştırmayın: salondan bağımsız eski yetkileri geri getirirler.

**İlk salonu yayına alın** (yayında olmayan salon müşteriye görünmez):

```sql
UPDATE public.salons
SET slug = 'usta-berber', name = 'Usta Berber',
    city = 'İstanbul', district = 'Kadıköy', address = 'Açık adres',
    latitude = 40.9903, longitude = 29.0275, is_published = TRUE
WHERE slug = 'ilk-salon';
```

**Yeni salon:** berber uygulamada "Salonunu ekle" ile hesap açar ve salonunu kurar (taslak).
Hizmetlerini ekleyip yayına başvurur; platform sahibi onaylar (`012_salon_onboarding.sql`
sonundaki "ONAY" sorguları).

**Storage Bucket'larını Oluştur:**
Supabase Dashboard → Storage → New Bucket:
- `catalog-images` (Public: ✅) — yoksa `005_admin.sql` oluşturur; dosya sınırını (5 MB; JPEG, PNG, WebP) her durumda o ayarlar
- `avatars` (Public: ✅)

### 3. Flutter Bağımlılıklarını Yükle

```bash
flutter pub get
```

### 4. Çalıştır

```bash
# Web (katalog için önerilen)
flutter run -d chrome

# Android/iOS
flutter run

# Salon ve koltuk adresi (web adresleri # ile başlar)
# http://localhost:PORT/#/s/usta-berber?koltuk=1
# http://localhost:PORT/#/s/usta-berber?koltuk=2
```

Tarayıcı konumu yalnız `https` veya `localhost` üzerinde verir.

### 5. Web'de Yayınla (Cloudflare Pages)

Yayın adresi: **https://kuafor-an2.pages.dev** (Cloudflare Pages projesi `kuafor`).

```powershell
flutter build web --release
npx --yes wrangler@4 login          # ilk sefer: tarayıcıda Cloudflare izni
npx --yes wrangler@4 pages deploy build/web --project-name kuafor --branch main --commit-dirty=true
```

`.env` derlemeye girer; içinde yalnızca Supabase adresi ve anon key olmalı. Klasör adındaki
"ö" araçları bozarsa projeyi ASCII bir yola kopyalayıp orada derleyin.

---

## 🗄️ Veritabanı Şeması

```
salons              → Berber salonları (konum, yayın durumu)
staff               → Personel (usta / çırak)
services            → Hizmetler (master / apprentice / both)
breaks              → Mola saatleri (tekrarlayan veya tek seferlik)
appointments        → Ana randevu kaydı
appointment_segments → Birleşik hizmetlerde personel zaman dilimleri
blocked_slots       → Manuel "Dolu" işaretleme
catalog_items       → Katalog görseli ve ürün kayıtları
```

### Çakışma Önleme (GiST Exclusion)

```sql
EXCLUDE USING GIST (
    staff_id WITH =,
    tstzrange(starts_at, ends_at, '[)') WITH &&
) WHERE (NOT is_cancelled)
```
Aynı personele aynı anda iki randevu **imkânsız** — veritabanı seviyesinde garanti.

İptal edilen randevular kısıtın dışındadır (`007`): `is_cancelled` randevu
durumundan tetikleyiciyle yazılır, saat yeniden alınabilir. Saat bu arada
dolmuşsa iptal geri alınamaz.

---

## 📱 Ekranlar

### Berber Bul (`/`)
- "En Yakın Berberleri Göster": tarayıcıdan konum izni ister, salonları uzaklığa göre sıralar; konum saklanmaz
- Ad, il veya ilçe araması (Türkçe harfsiz yazım da bulur)
- Konum şu an yalnız web'de alınır

### Salon Sayfası (`/s/<salon>`)
- NFC/QR: `https://your-domain/#/s/<salon>?koltuk=1`
- Tab'lar: Tümü | Klasik | Fade | Sakal | Özel | Fiyat Listesi | Ürünler
- Modele dokunup "Bu Saç Modelini İstiyorum": model adı randevu notu olur, usta panelinde görünür
- "Hemen Randevu Al": model seçmeden randevu

### Randevu Alma (`/s/<salon>/book`)
1. Hizmet seç (fiyat, süre, rol rozeti)
2. Tarih seç (Türkçe takvim, 60 gün)
3. Uygun saat seç (slot grid, yeşil/kırmızı renk kodu)
4. Müşteri bilgisi (ad zorunlu, telefon opsiyonel)
5. Onay özeti + rezervasyon
- Geri bir adım geri gider; saat bu arada dolduysa güncel saatlerle saat adımına dönülür

### Personel Girişi (`/login`)
- E-posta + şifre (Supabase Auth), oturum cihazda saklanır
- Oturum yoksa `/dashboard` ve `/admin` → `/login`'e yönlenir; girişten sonra istenen sayfaya dönülür
- Yetki veritabanında `is_staff()` ile kontrol edilir (`staff.user_id`)

### Usta Dashboard (`/dashboard`)
- Günlük istatistik bar (toplam, tamamlandı, bekliyor, ciro)
- Randevu kartları: müşteri, hizmet, personel segmentleri
- Tek dokunuş: ✅ Tamamlandı / ❌ İptal
- FAB: `+ 30dk Dolu İşaretle`
- Supabase Realtime ile canlı güncelleme
- Yöneticiye üst çubukta yönetim paneli düğmesi

### Yönetim Paneli (`/admin`)
- Oturum + yönetici yetkisi gerekir (`is_admin()`, `005_admin.sql`); yetkisize bölüm açılmaz
- Geniş ekranda yan menü, telefonda alt menü
- `/admin/services`: hizmet ekle, düzenle, yukarı/aşağı sırala, aktif/pasif (silme yok)
- Sıra numaraları tek tek yazılır; bağlantı koparsa liste veritabanındaki haliyle yeniden okunur
- `/admin/staff`: personel ekle, aktif/pasif (silme yok); pasife alırken ileri tarihli randevu sayısı gösterilir, randevular otomatik iptal edilmez
- `/admin/staff/:id`: ad, rol, telefon, mesai; haftalık ve tek seferlik mola ekle, düzenle, sil. İzin günü, mesai boyu süren mola olarak girilir
- Randevuları rol başına **en eski kayıtlı** aktif usta ve çırak alır; panelde "Randevu alıyor" etiketiyle gösterilir. Aktif usta yoksa hiçbir hizmete randevu alınamaz
- `/admin/catalog`: katalog kaydı ekle, düzenle, gizle/göster, kategori içinde sırala, sil
- Katalog görseli panelden yüklenemiyor: dosya Supabase → Storage → `catalog-images/<salon-id>/` içine yüklenir, herkese açık adresi kayda yapıştırılır (salon klasörü dışındaki dosyayı panel silemez)
- Kayıt silinince `catalog-images` içindeki görsel dosyası da silinir (başka kayıt aynı dosyayı kullanıyorsa kalır). Dış adreslere ve görsel adresi değiştirilen kaydın eski dosyasına dokunulmaz

---

## 🧮 Slot Algoritması (`SlotCalculator`)

```
1. İlk çalışacak kişinin mesaisi → 30'ar dk aday slotlar üret
   (usta hizmeti: usta; çırak ve "both" hizmetleri: çırak)
2. "Both" hizmetler için:
   - Çırak penceresi [slot_start, slot_start + apprentice_min)
   - Usta penceresi [çırak_bitiş, çırak_bitiş + master_min)
3. Her pencere, o işi yapanın mesaisine sığmıyorsa → slot listelenmez
4. Randevu, "Dolu" bloğu veya molayla çakışıyorsa (ya da saat geçmişse)
   → UNAVAILABLE
```

`book_appointment()` aynı kuralları sunucuda da doğrular (`006`).

**Zaman karmaşıklığı:** O(n × m) — n slot sayısı, m mevcut randevu sayısı

---

## 🔐 Güvenlik

`008` sonrası: müşteri (anonim) hiçbir tabloya doğrudan erişemez; personel yalnız **kendi
salonunun** verisini görür.

| Tablo | Okuma (kendi salonu) | Yazma (kendi salonu) |
|-------|----------------------|----------------------|
| `salons` | Personel | Yalnız SQL Editor |
| `staff` | Personel | Admin (ekle, güncelle) |
| `services` | Personel (pasifler dahil) | Admin (ekle, güncelle) |
| `breaks` | Personel | Admin (ekle, güncelle, sil) |
| `appointments` | Personel | Personel (yalnız `status`); müşteri `book_appointment()` ile |
| `appointment_segments` | Personel | Sadece `book_appointment()` |
| `blocked_slots` | Personel | Personel |
| `catalog_items` | Personel (gizliler yalnız admin) | Admin (ekle, güncelle, sil) |
| `catalog-images` (Storage) | Herkese açık | Admin, yalnız `<salon-id>/` klasörü |

`service_role` tüm tablolara yazabilir.

Müşteri tarafı yalnız şu fonksiyonları kullanır: `find_salons`, `get_salon`,
`get_salon_services`, `get_salon_catalog`, `get_salon_staff`, `get_staff_breaks`,
`get_busy_ranges`, `book_appointment`. Müşteri adı/telefonu ve personel telefonu dönmez.

**Personel hesabı ekleme:** Authentication → Users → Add user, ardından
`UPDATE staff SET user_id = '<auth-user-id>' WHERE id = '<staff-id>';`
Authentication → Providers → Email altında yeni kayıtları (sign up) kapatın.

**Yönetici (admin) belirleme:** hesabı bağladıktan sonra SQL Editor'de
`UPDATE staff SET is_admin = TRUE WHERE id = '<staff-id>';`
`user_id` ve `is_admin` API üzerinden değiştirilemez; son aktif admin pasife
alınamaz ve yetkisi kaldırılamaz.

> ℹ️ Windows'ta proje klasörünün adında Türkçe karakter (ör. `kuaför`) varsa `flutter analyze` çöküyor. Klasör adını ASCII yapın (ör. `kuafor`).

---

## 📦 Bağımlılıklar

| Paket | Amaç |
|-------|------|
| `supabase_flutter` | Backend & Realtime |
| `flutter_bloc` | State management |
| `go_router` | Navigasyon & URL parametreleri |
| `get_it` | Dependency injection |
| `table_calendar` | Tarih seçici |
| `cached_network_image` | Supabase Storage görsel önbelleği |
| `flutter_staggered_grid_view` | Masonry galeri |
| `shimmer` | Yükleme iskelet animasyonu |
| `flutter_dotenv` | `.env` konfigürasyonu |
| `intl` | Tarih/saat formatlama |

---

## 📁 Proje Yapısı

```
kuafor/
├── .env                         ← Kimlik bilgileri (git'e ekleme!)
├── .env.example                 ← Şablon
├── pubspec.yaml
├── supabase/
│   ├── migrations/
│   │   ├── 001_initial_schema.sql
│   │   ├── 002_storage_policies.sql
│   │   ├── 003_tighten_rls.sql
│   │   ├── 004_realtime_publication.sql
│   │   ├── 005_admin.sql
│   │   ├── 006_booking_validation.sql
│   │   ├── 007_cancelled_segments.sql
│   │   └── 008_salons.sql
│   └── seed.sql
├── assets/images/               ← Yerel görseller (opsiyonel)
└── lib/
    ├── main.dart
    ├── core/
    │   ├── constants/           app_colors.dart, app_strings.dart
    │   ├── di/                  injection_container.dart
    │   ├── errors/              failures.dart
    │   ├── router/              app_router.dart
    │   ├── supabase/            supabase_config.dart
    │   └── theme/               app_theme.dart
    ├── features/
    │   ├── admin/               Yönetim paneli kabuğu ve yetki
    │   ├── appointment/         Randevu alma akışı
    │   ├── auth/                Personel girişi
    │   ├── catalog/             Dijital katalog
    │   ├── dashboard/           Usta yönetim ekranı
    │   ├── salon/               Berber bulma ve konum
    │   ├── service/             Hizmet katmanı
    │   └── staff/               Personel katmanı
    └── shared/widgets/          AppButton, AppCard
```

---

## 🛣️ Yol Haritası (Gelecek)

- [x] Admin paneli (hizmet/personel/mola/katalog yönetimi)
- [x] Çok salon temeli ve en yakın berberi bulma
- [ ] Salon kaydı ve salon ayarları ekranı (ad, adres, konum, yayın)
- [ ] Müşteriye berber (personel) seçtirme, randevu iptali
- [ ] Randevu hız sınırı ve telefon doğrulaması
- [ ] Android / iOS (konum paketi gerekir)
- [ ] Panelden katalog görseli yükleme
- [ ] SMS bildirim (Twilio entegrasyonu)
- [ ] İstatistik ve raporlama ekranı
- [ ] Müşteri geçmiş randevu görüntüleme
- [ ] Push notification (Firebase FCM)
- [ ] White-label konfigürasyon (logo, renk, salon adı)
