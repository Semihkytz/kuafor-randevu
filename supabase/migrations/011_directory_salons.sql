-- ============================================================
-- Kuaför Sistemi - Rehber salonları (OpenStreetMap)
-- Version: 011
--
--   * salons.source: 'app' (sisteme katılan) veya 'osm' (OpenStreetMap
--     rehber kaydı). salons.booking_enabled: online randevu açık mı.
--   * Rehber salonları listede ve aramada görünür (ad, adres, uzaklık,
--     telefon, çalışma saati) ama randevu alınamaz ve salon sayfası açılmaz.
--   * Konum verilmezse katılan salonlar önce gelir.
--   * OSM verisi ODbL lisanslıdır: uygulama "© OpenStreetMap katkıcıları"
--     yazar. Aktarım: supabase/import/osm_berberler.py (tekrar çalıştırılabilir,
--     osm_ref ile günceller).
--
-- 010'dan sonra çalıştırılır; tekrar çalıştırılabilir.
-- ============================================================

BEGIN;

ALTER TABLE public.salons
    ADD COLUMN IF NOT EXISTS source TEXT NOT NULL DEFAULT 'app',
    ADD COLUMN IF NOT EXISTS booking_enabled BOOLEAN NOT NULL DEFAULT TRUE,
    ADD COLUMN IF NOT EXISTS osm_ref TEXT,
    ADD COLUMN IF NOT EXISTS opening_hours TEXT;

ALTER TABLE public.salons
    DROP CONSTRAINT IF EXISTS salons_source_valid,
    ADD CONSTRAINT salons_source_valid CHECK (source IN ('app', 'osm')),
    DROP CONSTRAINT IF EXISTS salons_osm_ref_unique,
    ADD CONSTRAINT salons_osm_ref_unique UNIQUE (osm_ref),
    DROP CONSTRAINT IF EXISTS salons_osm_ref_required,
    ADD CONSTRAINT salons_osm_ref_required CHECK ((source = 'osm') = (osm_ref IS NOT NULL)),
    DROP CONSTRAINT IF EXISTS salons_opening_hours_length,
    ADD CONSTRAINT salons_opening_hours_length CHECK (length(opening_hours) <= 255);

CREATE INDEX IF NOT EXISTS idx_salons_published_location
    ON public.salons(is_published, latitude, longitude);

-- Dönüş tipi değiştiği için önce kaldırılır (find_available_salons
-- find_salons'u kullanır).
DROP FUNCTION IF EXISTS public.find_available_salons(DOUBLE PRECISION, DOUBLE PRECISION, TEXT, INTEGER);
DROP FUNCTION IF EXISTS public.find_salons(DOUBLE PRECISION, DOUBLE PRECISION, TEXT);

CREATE FUNCTION public.find_salons(
    p_latitude  DOUBLE PRECISION DEFAULT NULL,
    p_longitude DOUBLE PRECISION DEFAULT NULL,
    p_search    TEXT DEFAULT NULL
)
RETURNS TABLE (
    id UUID, slug TEXT, name TEXT, city TEXT, district TEXT, address TEXT,
    phone TEXT, latitude DOUBLE PRECISION, longitude DOUBLE PRECISION,
    distance_km DOUBLE PRECISION,
    source TEXT, booking_enabled BOOLEAN, opening_hours TEXT
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT s.id, s.slug, s.name, s.city, s.district, s.address, s.phone,
           s.latitude, s.longitude,
           CASE WHEN p_latitude IS NULL OR p_longitude IS NULL
                     OR s.latitude IS NULL THEN NULL
                ELSE 2 * 6371 * asin(sqrt(least(1.0,
                    power(sin(radians(s.latitude - p_latitude) / 2), 2)
                    + cos(radians(p_latitude)) * cos(radians(s.latitude))
                      * power(sin(radians(s.longitude - p_longitude) / 2), 2))))
           END AS distance_km,
           s.source, s.booking_enabled, s.opening_hours
    FROM public.salons s
    WHERE s.is_published
      AND (nullif(btrim(p_search), '') IS NULL
           OR strpos(
                public.search_fold(concat_ws(' ', s.name, s.district, s.city)),
                public.search_fold(btrim(left(p_search, 80)))) > 0)
    ORDER BY distance_km ASC NULLS LAST, s.booking_enabled DESC, s.name, s.id
    LIMIT 100;
$$;

CREATE FUNCTION public.find_available_salons(
    p_latitude  DOUBLE PRECISION DEFAULT NULL,
    p_longitude DOUBLE PRECISION DEFAULT NULL,
    p_search    TEXT DEFAULT NULL,
    p_days      INTEGER DEFAULT 3
)
RETURNS TABLE (
    id UUID, slug TEXT, name TEXT, city TEXT, district TEXT, address TEXT,
    phone TEXT, latitude DOUBLE PRECISION, longitude DOUBLE PRECISION,
    distance_km DOUBLE PRECISION,
    source TEXT, booking_enabled BOOLEAN, opening_hours TEXT,
    next_free_at TIMESTAMPTZ,
    free_slots_today INTEGER,
    min_price NUMERIC
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    WITH salon AS (
        SELECT * FROM public.find_salons(p_latitude, p_longitude, p_search)
    ),
    -- Yalnızca randevusu açık salonların boş saati hesaplanır.
    bookable AS (
        SELECT * FROM salon WHERE booking_enabled
    ),
    today AS (
        SELECT (now() AT TIME ZONE 'Europe/Istanbul')::date AS day
    ),
    crew AS (
        SELECT DISTINCT ON (p.salon_id, p.role)
               p.id, p.salon_id, p.role, p.working_start, p.working_end
        FROM public.staff p
        JOIN bookable s ON s.id = p.salon_id
        WHERE p.is_active
        ORDER BY p.salon_id, p.role, p.created_at, p.id
    ),
    quick AS (
        SELECT v.salon_id, v.assigned_role::text AS role,
               min(v.duration_minutes) AS minutes
        FROM public.services v
        JOIN bookable s ON s.id = v.salon_id
        WHERE v.is_active AND v.assigned_role <> 'both'
        GROUP BY v.salon_id, v.assigned_role
    ),
    candidate AS (
        SELECT c.salon_id, c.id AS staff_id, d.day,
               d.day + c.working_start + make_interval(mins => 30 * k)
                   AS local_start,
               d.day + c.working_start + make_interval(mins => 30 * k + q.minutes)
                   AS local_end
        FROM crew c
        JOIN quick q ON q.salon_id = c.salon_id AND q.role = c.role::text
        CROSS JOIN today t
        CROSS JOIN LATERAL (
            SELECT t.day + i AS day
            FROM generate_series(
                0, least(greatest(coalesce(p_days, 3), 1), 7) - 1) AS i
        ) d
        CROSS JOIN LATERAL generate_series(
            0,
            floor((extract(epoch FROM (c.working_end - c.working_start)) / 60
                   - q.minutes) / 30)::int
        ) AS k
        WHERE EXISTS (SELECT 1 FROM crew m
                      WHERE m.salon_id = c.salon_id AND m.role = 'master')
    ),
    free AS (
        SELECT x.salon_id, x.day,
               x.local_start AT TIME ZONE 'Europe/Istanbul' AS starts_at
        FROM candidate x
        WHERE x.local_start AT TIME ZONE 'Europe/Istanbul' >= now()
          AND NOT EXISTS (
              SELECT 1 FROM public.breaks b
              WHERE b.staff_id = x.staff_id
                AND (b.day_of_week = extract(isodow FROM x.day)::int
                     OR b.break_date = x.day)
                AND b.start_time < x.local_end::time
                AND b.end_time   > x.local_start::time)
          AND NOT EXISTS (
              SELECT 1 FROM public.blocked_slots b
              WHERE b.staff_id = x.staff_id
                AND b.starts_at < x.local_end   AT TIME ZONE 'Europe/Istanbul'
                AND b.ends_at   > x.local_start AT TIME ZONE 'Europe/Istanbul')
          AND NOT EXISTS (
              SELECT 1 FROM public.appointment_segments g
              WHERE g.staff_id = x.staff_id
                AND NOT g.is_cancelled
                AND g.starts_at < x.local_end   AT TIME ZONE 'Europe/Istanbul'
                AND g.ends_at   > x.local_start AT TIME ZONE 'Europe/Istanbul')
    )
    SELECT s.id, s.slug, s.name, s.city, s.district, s.address, s.phone,
           s.latitude, s.longitude, s.distance_km,
           s.source, s.booking_enabled, s.opening_hours,
           (SELECT min(f.starts_at) FROM free f WHERE f.salon_id = s.id),
           (SELECT count(DISTINCT f.starts_at)::int FROM free f
            WHERE f.salon_id = s.id AND f.day = t.day),
           (SELECT min(v.price) FROM public.services v
            WHERE v.salon_id = s.id AND v.is_active)
    FROM salon s
    CROSS JOIN today t
    ORDER BY s.distance_km ASC NULLS LAST, s.booking_enabled DESC, s.name, s.id;
$$;

-- Salon sayfası ve randevu yalnızca katılan salonlar için.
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
    WHERE s.slug = p_slug AND s.is_published AND s.booking_enabled;
$$;

REVOKE ALL ON FUNCTION
    public.find_salons(DOUBLE PRECISION, DOUBLE PRECISION, TEXT),
    public.find_available_salons(DOUBLE PRECISION, DOUBLE PRECISION, TEXT, INTEGER)
FROM PUBLIC;
GRANT EXECUTE ON FUNCTION
    public.find_salons(DOUBLE PRECISION, DOUBLE PRECISION, TEXT),
    public.find_available_salons(DOUBLE PRECISION, DOUBLE PRECISION, TEXT, INTEGER)
TO anon, authenticated;

COMMIT;
