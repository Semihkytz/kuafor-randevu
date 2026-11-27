-- ============================================================
-- Kuaför Sistemi - "Salonunu ekle": berberin kendi salonunu kurması
-- Version: 012
--
--   * register_salon(): giriş yapmış ve henüz salonu olmayan kullanıcı
--     salonunu kurar. Salon TASLAK (yayında değil) açılır; kullanıcı o
--     salonun ustası ve yöneticisi olur. Hesap başına bir salon.
--   * Yönetici salon bilgilerini (ad, adres, telefon, konum) panelden
--     düzenler. Yayın durumu, kaynak ve adres (slug) değiştirilemez.
--   * request_salon_publish(): yayına alma başvurusu. En az bir aktif usta,
--     bir aktif hizmet ve konum gerekir. Yayına alma platform sahibinin
--     onayıyladır (aşağıdaki "ONAY").
--
-- 011'den sonra çalıştırılır; tekrar çalıştırılabilir.
-- ============================================================

BEGIN;

ALTER TABLE public.salons
    ADD COLUMN IF NOT EXISTS publish_requested_at TIMESTAMPTZ;

-- ── Salon adresi (slug) üretimi ────────────────────────────────
-- "Bay Salon" → "bay-salon"; Türkçe harfler sadeleşir.
CREATE OR REPLACE FUNCTION public.make_salon_slug(p_name TEXT)
RETURNS TEXT
LANGUAGE sql
IMMUTABLE
SET search_path = public
AS $$
    SELECT coalesce(nullif(
        left(btrim(regexp_replace(public.search_fold(p_name),
                                  '[^a-z0-9]+', '-', 'g'), '-'), 40),
        ''), 'salon');
$$;

-- ── Salon kurma ────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.register_salon(
    p_salon_name    TEXT,
    p_owner_name    TEXT,
    p_city          TEXT,
    p_district      TEXT,
    p_address       TEXT,
    p_phone         TEXT,
    p_latitude      DOUBLE PRECISION,
    p_longitude     DOUBLE PRECISION,
    p_working_start TIME,
    p_working_end   TIME
)
RETURNS TABLE (salon_id UUID, slug TEXT)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_uid  UUID := auth.uid();
    v_base TEXT;
    v_slug TEXT;
    v_n    INTEGER := 1;
    v_id   UUID;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'Önce giriş yapın' USING ERRCODE = '42501';
    END IF;
    -- Aynı hesabın iki isteği aynı anda gelirse biri beklesin.
    PERFORM pg_advisory_xact_lock(hashtext('register_salon:' || v_uid::text));
    IF EXISTS (SELECT 1 FROM public.staff WHERE user_id = v_uid) THEN
        RAISE EXCEPTION 'Bu hesabın zaten bir salonu var' USING ERRCODE = 'P0001';
    END IF;

    p_salon_name := btrim(coalesce(p_salon_name, ''));
    p_owner_name := btrim(coalesce(p_owner_name, ''));
    IF length(p_salon_name) NOT BETWEEN 2 AND 80 THEN
        RAISE EXCEPTION 'Salon adı 2-80 karakter olmalı' USING ERRCODE = 'P0001';
    END IF;
    IF length(p_owner_name) NOT BETWEEN 2 AND 80 THEN
        RAISE EXCEPTION 'Adınız 2-80 karakter olmalı' USING ERRCODE = 'P0001';
    END IF;
    IF length(p_city) > 80 OR length(p_district) > 80
       OR length(p_address) > 200 OR length(p_phone) > 40 THEN
        RAISE EXCEPTION 'Bilgiler çok uzun' USING ERRCODE = 'P0001';
    END IF;
    IF (p_latitude IS NULL) <> (p_longitude IS NULL)
       OR p_latitude NOT BETWEEN -90 AND 90
       OR p_longitude NOT BETWEEN -180 AND 180 THEN
        RAISE EXCEPTION 'Geçersiz konum' USING ERRCODE = 'P0001';
    END IF;
    IF p_working_start IS NULL OR p_working_end IS NULL
       OR p_working_start >= p_working_end THEN
        RAISE EXCEPTION 'Mesai bitişi başlangıçtan sonra olmalı' USING ERRCODE = 'P0001';
    END IF;

    v_base := public.make_salon_slug(p_salon_name);
    v_slug := v_base;
    WHILE EXISTS (SELECT 1 FROM public.salons s WHERE s.slug = v_slug) LOOP
        v_n := v_n + 1;
        v_slug := v_base || '-' || v_n;
    END LOOP;

    INSERT INTO public.salons (slug, name, city, district, address, phone,
        latitude, longitude, is_published, source, booking_enabled)
    VALUES (v_slug, p_salon_name,
        nullif(btrim(p_city), ''), nullif(btrim(p_district), ''),
        nullif(btrim(p_address), ''), nullif(btrim(p_phone), ''),
        p_latitude, p_longitude, FALSE, 'app', TRUE)
    RETURNING id INTO v_id;

    INSERT INTO public.staff (name, role, working_start, working_end,
        is_active, is_admin, user_id, salon_id)
    VALUES (p_owner_name, 'master', p_working_start, p_working_end,
        TRUE, TRUE, v_uid, v_id);

    RETURN QUERY SELECT v_id, v_slug;
END;
$$;

REVOKE ALL ON FUNCTION public.register_salon(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT,
    DOUBLE PRECISION, DOUBLE PRECISION, TIME, TIME) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.register_salon(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT,
    DOUBLE PRECISION, DOUBLE PRECISION, TIME, TIME) TO authenticated;

-- ── Salon bilgilerini düzenleme (yönetici) ─────────────────────
-- Yalnızca bu sütunlar; yayın durumu, kaynak ve slug değişmez.
REVOKE UPDATE ON public.salons FROM authenticated;
GRANT UPDATE (name, city, district, address, phone, latitude, longitude)
    ON public.salons TO authenticated;

DROP POLICY IF EXISTS "salons_admin_update" ON public.salons;
CREATE POLICY "salons_admin_update" ON public.salons
    FOR UPDATE TO authenticated
    USING (id = (SELECT public.my_salon_id()) AND public.is_admin())
    WITH CHECK (id = (SELECT public.my_salon_id()) AND public.is_admin());

-- ── Yayına alma başvurusu ──────────────────────────────────────
-- Dönüş: 'published' (zaten yayında) veya 'pending' (başvuru alındı).
CREATE OR REPLACE FUNCTION public.request_salon_publish()
RETURNS TEXT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_salon public.salons%ROWTYPE;
    v_missing TEXT[] := ARRAY[]::TEXT[];
BEGIN
    IF NOT public.is_admin() THEN
        RAISE EXCEPTION 'Yalnızca salon yöneticisi başvurabilir' USING ERRCODE = '42501';
    END IF;
    SELECT * INTO v_salon FROM public.salons WHERE id = public.my_salon_id();
    IF v_salon.is_published THEN
        RETURN 'published';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM public.staff
                   WHERE salon_id = v_salon.id AND is_active AND role = 'master') THEN
        v_missing := v_missing || 'aktif usta'::text;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM public.services
                   WHERE salon_id = v_salon.id AND is_active) THEN
        v_missing := v_missing || 'en az bir hizmet'::text;
    END IF;
    IF v_salon.latitude IS NULL THEN
        v_missing := v_missing || 'konum'::text;
    END IF;
    IF cardinality(v_missing) > 0 THEN
        RAISE EXCEPTION 'Yayın için eksik: %', array_to_string(v_missing, ', ')
            USING ERRCODE = 'P0001';
    END IF;

    UPDATE public.salons SET publish_requested_at = now() WHERE id = v_salon.id;
    RETURN 'pending';
END;
$$;

REVOKE ALL ON FUNCTION public.request_salon_publish() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.request_salon_publish() TO authenticated;

COMMIT;

-- ============================================================
-- ONAY (platform sahibi, SQL Editor):
--   Bekleyen başvurular:
--     SELECT slug, name, city, district, publish_requested_at
--     FROM public.salons
--     WHERE NOT is_published AND publish_requested_at IS NOT NULL
--     ORDER BY publish_requested_at;
--   Yayına al:
--     UPDATE public.salons
--     SET is_published = TRUE, publish_requested_at = NULL
--     WHERE slug = '<slug>';
-- ============================================================
