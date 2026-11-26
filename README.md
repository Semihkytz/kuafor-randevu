# ✂️ Kuaför — White-Label Randevu & Dijital Katalog Sistemi

Butik kuaför/berber salonları için Flutter (mobil/web) + Supabase tabanlı; randevu yönetimi, personel takibi ve koltuk başı dijital katalog sistemi.

---

## 🚀 Özellikler

| Modül | Açıklama |
|-------|----------|
| **Koltuk Başı Katalog** | `?koltuk=1` URL parametresiyle açılan NFC/QR uyumlu galeri |
| **Akıllı Randevu** | Çakışma önleyici slot algoritması (usta + çırak koordinasyonu) |
| **Usta Dashboard** | Günlük akış ekranı, tek dokunuş durum güncelleme, realtime |
| **Personel Girişi** | Supabase Auth (e-posta + şifre), dashboard yönlendirme korumalı |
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
│   ├── service/     → hizmet listesi
│   ├── staff/       → personel entity/model
│   └── auth/        → personel girişi (Supabase Auth)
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

# 5. Başlangıç verileri
supabase/seed.sql
```

**Storage Bucket'larını Oluştur:**
Supabase Dashboard → Storage → New Bucket:
- `catalog-images` (Public: ✅)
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

# Belirli koltuk URL'si ile web
# http://localhost:PORT/?koltuk=1
# http://localhost:PORT/?koltuk=2
```

---

## 🗄️ Veritabanı Şeması

```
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
)
```
Aynı personele aynı anda iki randevu **imkânsız** — veritabanı seviyesinde garanti.

---

## 📱 Ekranlar

### Koltuk Başı Katalog (`/`)
- URL: `http://your-domain/?koltuk=1`
- Tab'lar: Tümü | Klasik | Fade | Sakal | Özel | Fiyat Listesi | Ürünler
- Sabit alt bar: "Bu Saç Modelini İstiyorum" + "Hemen Randevu Al"

### Randevu Alma (`/book`)
1. Hizmet seç (fiyat, süre, rol rozeti)
2. Tarih seç (table_calendar)
3. Uygun saat seç (slot grid, yeşil/kırmızı renk kodu)
4. Müşteri bilgisi (ad zorunlu, telefon opsiyonel)
5. Onay özeti + rezervasyon

### Personel Girişi (`/login`)
- E-posta + şifre (Supabase Auth), oturum cihazda saklanır
- Oturum yoksa `/dashboard` → `/login`'e yönlenir
- Yetki veritabanında `is_staff()` ile kontrol edilir (`staff.user_id`)

### Usta Dashboard (`/dashboard`)
- Günlük istatistik bar (toplam, tamamlandı, bekliyor, ciro)
- Randevu kartları: müşteri, hizmet, personel segmentleri
- Tek dokunuş: ✅ Tamamlandı / ❌ İptal
- FAB: `+ 30dk Dolu İşaretle`
- Supabase Realtime ile canlı güncelleme

---

## 🧮 Slot Algoritması (`SlotCalculator`)

```
1. Çalışma saatleri → 30'ar dk aday slotlar üret
2. Her slot için:
   - Mevcut randevular + manuel bloklar → çakışma kontrolü
   - Molalar → çakışma kontrolü
3. "Both" hizmetler için:
   - Çırak penceresi [slot_start, slot_start + apprentice_min)
   - Usta penceresi [çırak_bitiş, çırak_bitiş + master_min)
   - Her iki pencere de BOS ise → slot AVAILABLE
4. Çalışma saati sınırı aşıyorsa → UNAVAILABLE
```

**Zaman karmaşıklığı:** O(n × m) — n slot sayısı, m mevcut randevu sayısı

---

## 🔐 Güvenlik

| Tablo | Okuma | Yazma |
|-------|-------|-------|
| `staff` | Herkese açık (aktif) | Sadece service_role |
| `services` | Herkese açık | Sadece service_role |
| `appointments` | Sadece personel | Personel (durum güncelleme); müşteri `book_appointment()` RPC ile |
| `appointment_segments` | Sadece personel | Sadece `book_appointment()` RPC |
| `blocked_slots` | Sadece personel | Sadece personel |
| `catalog_items` | Herkese açık (görünür) | Sadece service_role |

Müşteri tarafı müsaitliği `get_busy_ranges()` ile okur — bu fonksiyon yalnızca dolu zaman aralıklarını döndürür, müşteri adı/telefonu dönmez.

**Personel hesabı ekleme:** Authentication → Users → Add user, ardından
`UPDATE staff SET user_id = '<auth-user-id>' WHERE id = '<staff-id>';`
Authentication → Providers → Email altında yeni kayıtları (sign up) kapatın.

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
kuaför/
├── .env                         ← Kimlik bilgileri (git'e ekleme!)
├── .env.example                 ← Şablon
├── pubspec.yaml
├── supabase/
│   ├── migrations/
│   │   ├── 001_initial_schema.sql
│   │   └── 002_storage_policies.sql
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
    │   ├── appointment/         Randevu alma akışı
    │   ├── auth/                Personel girişi
    │   ├── catalog/             Dijital katalog
    │   ├── dashboard/           Usta yönetim ekranı
    │   ├── service/             Hizmet katmanı
    │   └── staff/               Personel katmanı
    └── shared/widgets/          AppButton, AppCard
```

---

## 🛣️ Yol Haritası (Gelecek)

- [ ] Admin paneli (hizmet/personel/katalog CRUD)
- [ ] SMS bildirim (Twilio entegrasyonu)
- [ ] İstatistik ve raporlama ekranı
- [ ] Müşteri geçmiş randevu görüntüleme
- [ ] Push notification (Firebase FCM)
- [ ] White-label konfigürasyon (logo, renk, salon adı)
