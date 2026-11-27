-- ============================================================
-- Kuaför Sistemi - Çok salon: her berber kendi verisini yönetir
-- Version: 008
--
--   * salons tablosu (ad, il/ilçe, adres, konum, yayın durumu).
--   * staff / services / catalog_items bir salona bağlanır. Mevcut kayıtlar
--     "ilk-salon" adlı salona taşınır.
--   * Personel ve yönetici yalnızca KENDİ salonunun verisini okur / yazar.
--   * Müşteri tabloları doğrudan okuyamaz; yalnızca SECURITY DEFINER
--     fonksiyonları kullanır: find_salons, get_salon, get_salon_services,
--     get_salon_catalog, get_salon_staff, get_staff_breaks,
--     get_busy_ranges, book_appointment.
--   * Personel randevuda yalnızca durumu değiştirebilir (fiyat ve müşteri
--     bilgisi değiştirilemez).
--
-- 001 → 007'den sonra çalıştırılır. Tek transaction'dır, tekrar
-- çalıştırılabilir.
-- Uygulama ile BİRLİKTE yayınlanmalı: eski istemci bu dosyadan sonra
-- hizmet, personel ve katalog okuyamaz.
-- DİKKAT: bundan sonra 001 → 007'yi yeniden çalıştırmayın; eski, salondan
-- bağımsız yetkileri geri getirirler. (Zorunlu kalırsanız ardından bu
-- dosyayı tekrar çalıştırın.)
-- ============================================================

BEGIN;

-- ── Salonlar ───────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS public.salons (
    id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    slug         TEXT NOT NULL UNIQUE,
    name         TEXT NOT NULL,
    city         TEXT,
    district     TEXT,
    address      TEXT,
    phone        TEXT,
    latitude     DOUBLE PRECISION,
    longitude    DOUBLE PRECISION,
    -- Yalnızca yayındaki salonlar müşteriye görünür.
    is_published BOOLEAN NOT NULL DEFAULT FALSE,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT salons_slug_format CHECK (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
    CONSTRAINT salons_name_length CHECK (length(btrim(name)) BETWEEN 1 AND 80),
    CONSTRAINT salons_location_pair CHECK ((latitude IS NULL) = (longitude IS NULL)),
    CONSTRAINT salons_latitude_range CHECK (latitude BETWEEN -90 AND 90),
    CONSTRAINT salons_longitude_range CHECK (longitude BETWEEN -180 AND 180)
);

DROP TRIGGER IF EXISTS trg_salons_updated_at ON public.salons;
CREATE TRIGGER trg_salons_updated_at
    BEFORE UPDATE ON public.salons
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

-- Mevcut tek salonun verisi buraya taşınır; boş kurulumda seed.sql da
-- buraya yazar. Adını, konumunu ve yayın durumunu siz ayarlarsınız.
INSERT INTO public.salons (slug, name)
SELECT 'ilk-salon', 'İlk Salon'
WHERE NOT EXISTS (SELECT 1 FROM public.salons);

-- ── Kayıtların salon bağı ──────────────────────────────────────
ALTER TABLE public.staff
    ADD COLUMN IF NOT EXISTS salon_id UUID REFERENCES public.salons(id);
ALTER TABLE public.services
    ADD COLUMN IF NOT EXISTS salon_id UUID REFERENCES public.salons(id);
ALTER TABLE public.catalog_items
    ADD COLUMN IF NOT EXISTS salon_id UUID REFERENCES public.salons(id);

UPDATE public.staff SET salon_id =
    (SELECT id FROM public.salons ORDER BY created_at, id LIMIT 1)
WHERE salon_id IS NULL;
UPDATE public.services SET salon_id =
    (SELECT id FROM public.salons ORDER BY created_at, id LIMIT 1)
WHERE salon_id IS NULL;
UPDATE public.catalog_items SET salon_id =
    (SELECT id FROM public.salons ORDER BY created_at, id LIMIT 1)
WHERE salon_id IS NULL;

CREATE INDEX IF NOT EXISTS idx_staff_salon    ON public.staff(salon_id);
CREATE INDEX IF NOT EXISTS idx_services_salon ON public.services(salon_id);
CREATE INDEX IF NOT EXISTS idx_catalog_salon  ON public.catalog_items(salon_id);

-- Giriş yapan aktif personelin salonu; personel değilse boş.
CREATE OR REPLACE FUNCTION public.my_salon_id()
RETURNS UUID
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT salon_id FROM public.staff
    WHERE user_id = auth.uid() AND is_active = TRUE;
$$;

REVOKE ALL ON FUNCTION public.my_salon_id() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.my_salon_id() TO authenticated;

-- Salon kimliği verilmeden eklenen kayıt: panelden ekleyenin salonu;
-- SQL Editor / seed.sql ile ekleniyorsa ve tek salon varsa o salon.
-- Başka salonun kimliğini yazmayı politikalar engeller.
CREATE OR REPLACE FUNCTION public.set_salon_id()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    IF NEW.salon_id IS NULL THEN
        NEW.salon_id := public.my_salon_id();
    END IF;
    IF NEW.salon_id IS NULL AND auth.uid() IS NULL
       AND (SELECT count(*) FROM public.salons) = 1 THEN
        SELECT id INTO NEW.salon_id FROM public.salons;
    END IF;
    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.set_salon_id() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_staff_set_salon ON public.staff;
CREATE TRIGGER trg_staff_set_salon
    BEFORE INSERT ON public.staff
    FOR EACH ROW EXECUTE FUNCTION public.set_salon_id();
DROP TRIGGER IF EXISTS trg_services_set_salon ON public.services;
CREATE TRIGGER trg_services_set_salon
    BEFORE INSERT ON public.services
    FOR EACH ROW EXECUTE FUNCTION public.set_salon_id();
DROP TRIGGER IF EXISTS trg_catalog_set_salon ON public.catalog_items;
CREATE TRIGGER trg_catalog_set_salon
    BEFORE INSERT ON public.catalog_items
    FOR EACH ROW EXECUTE FUNCTION public.set_salon_id();

ALTER TABLE public.staff         ALTER COLUMN salon_id SET NOT NULL;
ALTER TABLE public.services      ALTER COLUMN salon_id SET NOT NULL;
ALTER TABLE public.catalog_items ALTER COLUMN salon_id SET NOT NULL;

-- ── Son aktif yönetici koruması artık salon başına ─────────────
CREATE OR REPLACE FUNCTION public.protect_last_admin()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    IF OLD.is_admin AND OLD.is_active AND OLD.user_id IS NOT NULL
       AND NOT (NEW.is_admin AND NEW.is_active
                AND NEW.salon_id = OLD.salon_id) THEN
        -- İki admin aynı anda birbirini pasife alamasın.
        PERFORM pg_advisory_xact_lock(
            hashtext('public.staff.last_admin:' || OLD.salon_id::text));
        IF NOT EXISTS (
            SELECT 1 FROM public.staff
            WHERE id <> OLD.id
              AND salon_id = OLD.salon_id
              AND is_admin AND is_active AND user_id IS NOT NULL
        ) THEN
            RAISE EXCEPTION 'Son aktif yönetici pasife alınamaz ve yetkisi kaldırılamaz'
                USING ERRCODE = 'P0001';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.protect_last_admin() FROM PUBLIC, anon, authenticated;

-- ── Eski, salondan bağımsız politikaları kaldır ────────────────
-- service_role politikaları dışında hepsi silinir; eskisi kalırsa
-- (politikalar "veya" ile birleştiği için) salonlar birbirini görür.
DO $$
DECLARE
    p RECORD;
BEGIN
    FOR p IN
        SELECT policyname, tablename FROM pg_policies
        WHERE schemaname = 'public'
          AND tablename IN ('salons', 'staff', 'services', 'breaks',
                            'appointments', 'appointment_segments',
                            'blocked_slots', 'catalog_items')
          AND policyname NOT LIKE '%\_service\_role\_all'
    LOOP
        EXECUTE format('DROP POLICY %I ON public.%I', p.policyname, p.tablename);
    END LOOP;
END;
$$;

ALTER TABLE public.salons ENABLE ROW LEVEL SECURITY;

-- Müşteri (anon) hiçbir tabloya doğrudan erişmez.
REVOKE ALL ON public.salons, public.staff, public.services, public.breaks,
    public.appointments, public.appointment_segments, public.blocked_slots,
    public.catalog_items FROM anon;

-- ── Salon: personel kendi salonunu okur ────────────────────────
-- Yazma yalnızca SQL Editor'den (salon ayarları ekranı henüz yok).
CREATE POLICY "salons_member_read" ON public.salons
    FOR SELECT TO authenticated
    USING (id = (SELECT public.my_salon_id()));

-- ── Personel ───────────────────────────────────────────────────
CREATE POLICY "staff_salon_read" ON public.staff
    FOR SELECT TO authenticated
    USING (salon_id = (SELECT public.my_salon_id()));
CREATE POLICY "staff_salon_insert" ON public.staff
    FOR INSERT TO authenticated
    WITH CHECK (salon_id = (SELECT public.my_salon_id()) AND public.is_admin());
CREATE POLICY "staff_salon_update" ON public.staff
    FOR UPDATE TO authenticated
    USING (salon_id = (SELECT public.my_salon_id()) AND public.is_admin())
    WITH CHECK (salon_id = (SELECT public.my_salon_id()) AND public.is_admin());

-- ── Hizmetler (silme yok) ──────────────────────────────────────
CREATE POLICY "services_salon_read" ON public.services
    FOR SELECT TO authenticated
    USING (salon_id = (SELECT public.my_salon_id()));
CREATE POLICY "services_salon_insert" ON public.services
    FOR INSERT TO authenticated
    WITH CHECK (salon_id = (SELECT public.my_salon_id()) AND public.is_admin());
CREATE POLICY "services_salon_update" ON public.services
    FOR UPDATE TO authenticated
    USING (salon_id = (SELECT public.my_salon_id()) AND public.is_admin())
    WITH CHECK (salon_id = (SELECT public.my_salon_id()) AND public.is_admin());

-- ── Molalar ────────────────────────────────────────────────────
-- Alt sorgu staff politikasından geçer: yalnızca kendi salonunun personeli.
CREATE POLICY "breaks_salon_read" ON public.breaks
    FOR SELECT TO authenticated
    USING (staff_id IN (SELECT s.id FROM public.staff s
                        WHERE s.salon_id = (SELECT public.my_salon_id())));
CREATE POLICY "breaks_salon_insert" ON public.breaks
    FOR INSERT TO authenticated
    WITH CHECK (public.is_admin() AND staff_id IN (
        SELECT s.id FROM public.staff s
        WHERE s.salon_id = (SELECT public.my_salon_id())));
CREATE POLICY "breaks_salon_update" ON public.breaks
    FOR UPDATE TO authenticated
    USING (public.is_admin() AND staff_id IN (
        SELECT s.id FROM public.staff s
        WHERE s.salon_id = (SELECT public.my_salon_id())))
    WITH CHECK (public.is_admin() AND staff_id IN (
        SELECT s.id FROM public.staff s
        WHERE s.salon_id = (SELECT public.my_salon_id())));
CREATE POLICY "breaks_salon_delete" ON public.breaks
    FOR DELETE TO authenticated
    USING (public.is_admin() AND staff_id IN (
        SELECT s.id FROM public.staff s
        WHERE s.salon_id = (SELECT public.my_salon_id())));

-- ── Randevular ─────────────────────────────────────────────────
CREATE POLICY "appointments_salon_read" ON public.appointments
    FOR SELECT TO authenticated
    USING (service_id IN (SELECT v.id FROM public.services v
                          WHERE v.salon_id = (SELECT public.my_salon_id())));
CREATE POLICY "appointments_salon_update" ON public.appointments
    FOR UPDATE TO authenticated
    USING (service_id IN (SELECT v.id FROM public.services v
                          WHERE v.salon_id = (SELECT public.my_salon_id())))
    WITH CHECK (service_id IN (SELECT v.id FROM public.services v
                          WHERE v.salon_id = (SELECT public.my_salon_id())));

-- Yalnızca durum sütunu değiştirilebilir.
REVOKE UPDATE ON public.appointments FROM authenticated;
GRANT UPDATE (status) ON public.appointments TO authenticated;

CREATE POLICY "segments_salon_read" ON public.appointment_segments
    FOR SELECT TO authenticated
    USING (staff_id IN (SELECT s.id FROM public.staff s
                        WHERE s.salon_id = (SELECT public.my_salon_id())));

CREATE POLICY "blocked_salon_all" ON public.blocked_slots
    FOR ALL TO authenticated
    USING (staff_id IN (SELECT s.id FROM public.staff s
                        WHERE s.salon_id = (SELECT public.my_salon_id())))
    WITH CHECK (staff_id IN (SELECT s.id FROM public.staff s
                        WHERE s.salon_id = (SELECT public.my_salon_id())));

-- ── Katalog ────────────────────────────────────────────────────
CREATE POLICY "catalog_salon_read" ON public.catalog_items
    FOR SELECT TO authenticated
    USING (salon_id = (SELECT public.my_salon_id())
           AND (is_visible OR public.is_admin()));
CREATE POLICY "catalog_salon_insert" ON public.catalog_items
    FOR INSERT TO authenticated
    WITH CHECK (salon_id = (SELECT public.my_salon_id()) AND public.is_admin());
CREATE POLICY "catalog_salon_update" ON public.catalog_items
    FOR UPDATE TO authenticated
    USING (salon_id = (SELECT public.my_salon_id()) AND public.is_admin())
    WITH CHECK (salon_id = (SELECT public.my_salon_id()) AND public.is_admin());
CREATE POLICY "catalog_salon_delete" ON public.catalog_items
    FOR DELETE TO authenticated
    USING (salon_id = (SELECT public.my_salon_id()) AND public.is_admin());

-- ── Katalog görselleri: her salon kendi klasörü ────────────────
-- Dosya yolu: catalog-images/<salon-id>/<dosya>
DROP POLICY IF EXISTS "catalog_images_admin_insert" ON storage.objects;
DROP POLICY IF EXISTS "catalog_images_admin_update" ON storage.objects;
DROP POLICY IF EXISTS "catalog_images_admin_delete" ON storage.objects;
CREATE POLICY "catalog_images_admin_insert" ON storage.objects
    FOR INSERT TO authenticated
    WITH CHECK (bucket_id = 'catalog-images' AND public.is_admin()
        AND (storage.foldername(name))[1] = public.my_salon_id()::text);
CREATE POLICY "catalog_images_admin_update" ON storage.objects
    FOR UPDATE TO authenticated
    USING (bucket_id = 'catalog-images' AND public.is_admin()
        AND (storage.foldername(name))[1] = public.my_salon_id()::text)
    WITH CHECK (bucket_id = 'catalog-images' AND public.is_admin()
        AND (storage.foldername(name))[1] = public.my_salon_id()::text);
CREATE POLICY "catalog_images_admin_delete" ON storage.objects
    FOR DELETE TO authenticated
    USING (bucket_id = 'catalog-images' AND public.is_admin()
        AND (storage.foldername(name))[1] = public.my_salon_id()::text);

-- ── Müşteri fonksiyonları ──────────────────────────────────────

-- Arama için: Türkçe harfleri sadeleştirir ("kadikoy" → "Kadıköy").
CREATE OR REPLACE FUNCTION public.search_fold(p_text TEXT)
RETURNS TEXT
LANGUAGE sql
IMMUTABLE
AS $$
    SELECT lower(translate(p_text, 'İIıŞşĞğÜüÖöÇç', 'iiissgguuoocc'));
$$;

-- Yayındaki salonlar; konum verilirse en yakın önce (kuş uçuşu, km).
-- Müşterinin konumu saklanmaz.
CREATE OR REPLACE FUNCTION public.find_salons(
    p_latitude  DOUBLE PRECISION DEFAULT NULL,
    p_longitude DOUBLE PRECISION DEFAULT NULL,
    p_search    TEXT DEFAULT NULL
)
RETURNS TABLE (
    id UUID, slug TEXT, name TEXT, city TEXT, district TEXT, address TEXT,
    phone TEXT, latitude DOUBLE PRECISION, longitude DOUBLE PRECISION,
    distance_km DOUBLE PRECISION
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT s.id, s.slug, s.name, s.city, s.district, s.address, s.phone,
           s.latitude, s.longitude,
           -- Haversine. Konumlardan biri yoksa sonuç NULL.
           CASE WHEN p_latitude IS NULL OR p_longitude IS NULL
                     OR s.latitude IS NULL THEN NULL
                ELSE 2 * 6371 * asin(sqrt(least(1.0,
                    power(sin(radians(s.latitude - p_latitude) / 2), 2)
                    + cos(radians(p_latitude)) * cos(radians(s.latitude))
                      * power(sin(radians(s.longitude - p_longitude) / 2), 2))))
           END AS distance_km
    FROM public.salons s
    WHERE s.is_published
      AND (nullif(btrim(p_search), '') IS NULL
           OR strpos(
                public.search_fold(concat_ws(' ', s.name, s.district, s.city)),
                public.search_fold(btrim(left(p_search, 80)))) > 0)
    ORDER BY distance_km ASC NULLS LAST, s.name, s.id
    LIMIT 100;
$$;

CREATE OR REPLACE FUNCTION public.get_salon(p_slug TEXT)
RETURNS TABLE (
    id UUID, slug TEXT, name TEXT, city TEXT, district TEXT, address TEXT,
    phone TEXT, latitude DOUBLE PRECISION, longitude DOUBLE PRECISION
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT s.id, s.slug, s.name, s.city, s.district, s.address, s.phone,
           s.latitude, s.longitude
    FROM public.salons s
    WHERE s.slug = p_slug AND s.is_published;
$$;

CREATE OR REPLACE FUNCTION public.get_salon_services(p_salon_id UUID)
RETURNS SETOF public.services
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT v.* FROM public.services v
    JOIN public.salons s ON s.id = v.salon_id AND s.is_published
    WHERE v.salon_id = p_salon_id AND v.is_active
    ORDER BY v.display_order, v.created_at;
$$;

CREATE OR REPLACE FUNCTION public.get_salon_catalog(p_salon_id UUID)
RETURNS SETOF public.catalog_items
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT c.* FROM public.catalog_items c
    JOIN public.salons s ON s.id = c.salon_id AND s.is_published
    WHERE c.salon_id = p_salon_id AND c.is_visible
    ORDER BY c.display_order, c.created_at;
$$;

-- Telefon, hesap ve yetki bilgisi dönmez. En eski kayıt önce.
CREATE OR REPLACE FUNCTION public.get_salon_staff(p_salon_id UUID)
RETURNS TABLE (
    id UUID, name TEXT, role public.staff_role, avatar_url TEXT,
    working_start TIME, working_end TIME, is_active BOOLEAN
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT p.id, p.name, p.role, p.avatar_url,
           p.working_start, p.working_end, p.is_active
    FROM public.staff p
    JOIN public.salons s ON s.id = p.salon_id AND s.is_published
    WHERE p.salon_id = p_salon_id AND p.is_active
    ORDER BY p.created_at, p.id;
$$;

-- Bir personelin o günkü molaları (açıklama dönmez).
CREATE OR REPLACE FUNCTION public.get_staff_breaks(p_staff_id UUID, p_date DATE)
RETURNS TABLE (start_time TIME, end_time TIME)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT b.start_time, b.end_time
    FROM public.breaks b
    JOIN public.staff p ON p.id = b.staff_id AND p.is_active
    JOIN public.salons s ON s.id = p.salon_id AND s.is_published
    WHERE b.staff_id = p_staff_id
      AND (b.day_of_week = extract(isodow FROM p_date)::int
           OR b.break_date = p_date);
$$;

REVOKE ALL ON FUNCTION
    public.find_salons(DOUBLE PRECISION, DOUBLE PRECISION, TEXT),
    public.get_salon(TEXT),
    public.get_salon_services(UUID),
    public.get_salon_catalog(UUID),
    public.get_salon_staff(UUID),
    public.get_staff_breaks(UUID, DATE)
FROM PUBLIC;
GRANT EXECUTE ON FUNCTION
    public.find_salons(DOUBLE PRECISION, DOUBLE PRECISION, TEXT),
    public.get_salon(TEXT),
    public.get_salon_services(UUID),
    public.get_salon_catalog(UUID),
    public.get_salon_staff(UUID),
    public.get_staff_breaks(UUID, DATE)
TO anon, authenticated;

-- ── Randevu oluşturma (yeni sürüm) ─────────────────────────────
-- 006'daki kurallar aynen; ek olarak salon yayında olmalı ve personel
-- hizmetle aynı salonda olmalı.
CREATE OR REPLACE FUNCTION public.book_appointment(
    p_service_id     UUID,
    p_customer_name  TEXT,
    p_customer_phone TEXT,
    p_notes          TEXT,
    p_segments       JSONB
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_service       public.services%ROWTYPE;
    v_appt_id       UUID;
    v_seg           RECORD;
    v_staff         public.staff%ROWTYPE;
    v_local_start   TIMESTAMP;
    v_local_end     TIMESTAMP;
    v_expected_role TEXT;
    v_expected_min  INTEGER;
    v_previous_end  TIMESTAMPTZ;
    v_index         INTEGER := 0;
    v_count         INTEGER;
    v_result        JSONB;
BEGIN
    -- Hizmet (yayındaki bir salonun)
    SELECT v.* INTO v_service
    FROM public.services v
    JOIN public.salons s ON s.id = v.salon_id AND s.is_published
    WHERE v.id = p_service_id AND v.is_active = TRUE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Hizmet bulunamadı' USING ERRCODE = 'P0001';
    END IF;

    -- Müşteri bilgisi
    p_customer_name := btrim(coalesce(p_customer_name, ''));
    IF length(p_customer_name) = 0 OR length(p_customer_name) > 80 THEN
        RAISE EXCEPTION 'Geçersiz müşteri adı' USING ERRCODE = 'P0001';
    END IF;
    IF p_customer_phone IS NOT NULL AND length(p_customer_phone) > 20 THEN
        RAISE EXCEPTION 'Geçersiz telefon' USING ERRCODE = 'P0001';
    END IF;
    IF p_notes IS NOT NULL AND length(p_notes) > 500 THEN
        RAISE EXCEPTION 'Not çok uzun' USING ERRCODE = 'P0001';
    END IF;

    -- Segment sayısı hizmet tipine uymalı
    v_count := jsonb_array_length(coalesce(p_segments, '[]'::jsonb));
    IF (v_service.assigned_role = 'both' AND v_count <> 2)
       OR (v_service.assigned_role <> 'both' AND v_count <> 1) THEN
        RAISE EXCEPTION 'Geçersiz segment sayısı' USING ERRCODE = 'P0001';
    END IF;

    INSERT INTO public.appointments (service_id, customer_name, customer_phone, notes, status, total_price)
    VALUES (p_service_id, p_customer_name, nullif(btrim(p_customer_phone), ''), nullif(btrim(p_notes), ''),
            'pending', v_service.price)
    RETURNING id INTO v_appt_id;

    -- Dizideki sıra önemsiz: segmentler başlangıç saatine göre işlenir.
    FOR v_seg IN
        SELECT (e->>'staff_id')::uuid         AS staff_id,
               (e->>'starts_at')::timestamptz AS starts_at,
               (e->>'ends_at')::timestamptz   AS ends_at
        FROM jsonb_array_elements(p_segments) AS e
        ORDER BY 2
    LOOP
        v_index := v_index + 1;

        IF v_seg.starts_at IS NULL OR v_seg.ends_at IS NULL THEN
            RAISE EXCEPTION 'Geçersiz saat' USING ERRCODE = 'P0001';
        END IF;

        -- Bu dilimden beklenen rol ve süre.
        -- Birleşik hizmette önce çırak, hemen ardından usta çalışır.
        IF v_service.assigned_role <> 'both' THEN
            v_expected_role := v_service.assigned_role::text;
            v_expected_min  := v_service.duration_minutes;
        ELSIF v_index = 1 THEN
            v_expected_role := 'apprentice';
            v_expected_min  := v_service.apprentice_duration_minutes;
        ELSE
            v_expected_role := 'master';
            v_expected_min  := v_service.duration_minutes
                               - v_service.apprentice_duration_minutes;
        END IF;

        SELECT * INTO v_staff FROM public.staff
        WHERE id = v_seg.staff_id AND is_active = TRUE
          AND salon_id = v_service.salon_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'Personel bulunamadı' USING ERRCODE = 'P0001';
        END IF;
        IF v_staff.role::text <> v_expected_role THEN
            RAISE EXCEPTION 'Personel rolü hizmete uymuyor' USING ERRCODE = 'P0001';
        END IF;

        IF v_seg.ends_at - v_seg.starts_at <> make_interval(mins => v_expected_min) THEN
            RAISE EXCEPTION 'Süre hizmetle uyuşmuyor' USING ERRCODE = 'P0001';
        END IF;
        IF v_index > 1 AND v_seg.starts_at <> v_previous_end THEN
            RAISE EXCEPTION 'Çırak ve usta dilimleri bitişik olmalı' USING ERRCODE = 'P0001';
        END IF;
        v_previous_end := v_seg.ends_at;

        IF v_seg.starts_at < now() THEN
            RAISE EXCEPTION 'Geçmiş bir saate randevu alınamaz' USING ERRCODE = 'P0001';
        END IF;
        IF v_seg.starts_at > now() + INTERVAL '90 days' THEN
            RAISE EXCEPTION 'En fazla 90 gün sonrasına randevu alınabilir' USING ERRCODE = 'P0001';
        END IF;

        -- Salon saat dilimi: Europe/Istanbul
        v_local_start := v_seg.starts_at AT TIME ZONE 'Europe/Istanbul';
        v_local_end   := v_seg.ends_at   AT TIME ZONE 'Europe/Istanbul';

        -- Mesai saatleri içinde mi
        IF v_local_start::date <> v_local_end::date
           OR v_local_start::time < v_staff.working_start
           OR v_local_end::time > v_staff.working_end THEN
            RAISE EXCEPTION 'Mesai saatleri dışında' USING ERRCODE = 'P0001';
        END IF;

        -- Mola (haftalık veya o güne özel)
        IF EXISTS (
            SELECT 1 FROM public.breaks b
            WHERE b.staff_id = v_staff.id
              AND (b.day_of_week = extract(isodow FROM v_local_start)::int
                   OR b.break_date = v_local_start::date)
              AND b.start_time < v_local_end::time
              AND b.end_time   > v_local_start::time
        ) THEN
            RAISE EXCEPTION 'Bu saat dolu, lütfen başka saat seçin' USING ERRCODE = 'P0001';
        END IF;

        -- Personelin "Dolu" işaretlediği aralık
        IF EXISTS (
            SELECT 1 FROM public.blocked_slots b
            WHERE b.staff_id = v_staff.id
              AND b.starts_at < v_seg.ends_at
              AND b.ends_at   > v_seg.starts_at
        ) THEN
            RAISE EXCEPTION 'Bu saat dolu, lütfen başka saat seçin' USING ERRCODE = 'P0001';
        END IF;

        -- Başka randevuyla çakışmayı GiST exclusion engeller.
        INSERT INTO public.appointment_segments (appointment_id, staff_id, starts_at, ends_at)
        VALUES (v_appt_id, v_staff.id, v_seg.starts_at, v_seg.ends_at);
    END LOOP;

    -- İstemcinin beklediği şekilde döndür:
    -- *, services(name), appointment_segments(*, staff(name, role))
    SELECT to_jsonb(a)
        || jsonb_build_object('services', jsonb_build_object('name', v_service.name))
        || jsonb_build_object('appointment_segments', coalesce((
            SELECT jsonb_agg(to_jsonb(s) || jsonb_build_object(
                       'staff', jsonb_build_object('name', st.name, 'role', st.role))
                   ORDER BY s.starts_at)
            FROM public.appointment_segments s
            JOIN public.staff st ON st.id = s.staff_id
            WHERE s.appointment_id = a.id
        ), '[]'::jsonb))
    INTO v_result
    FROM public.appointments a
    WHERE a.id = v_appt_id;

    RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.book_appointment(UUID, TEXT, TEXT, TEXT, JSONB) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.book_appointment(UUID, TEXT, TEXT, TEXT, JSONB) TO anon, authenticated;

COMMIT;

-- ============================================================
-- KURULUM SONRASI (elle, SQL Editor):
--   İlk salonu adlandırıp yayına alın:
--     UPDATE public.salons
--     SET slug = 'usta-berber', name = 'Usta Berber',
--         city = 'İstanbul', district = 'Kadıköy', address = '...',
--         latitude = 40.9903, longitude = 29.0275, is_published = TRUE
--     WHERE slug = 'ilk-salon';
-- ============================================================
