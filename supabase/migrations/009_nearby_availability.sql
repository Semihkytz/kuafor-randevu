-- ============================================================
-- Kuaför Sistemi - Yakındaki berberlerin ilk boş saati ("Uber tarzı")
-- Version: 009
--
--   * find_available_salons(): find_salons() sonucuna her salonun
--     önümüzdeki günlerdeki İLK BOŞ randevu saatini, bugünkü boş saat
--     sayısını ve en düşük hizmet fiyatını ekler.
--   * Hesap uygulamadaki SlotCalculator ile aynıdır: mesai başından 30 dk
--     aralıklarla aday saat, mesai sonuna sığmalı; mola, "Dolu" işareti ve
--     iptal olmayan randevuyla çakışmamalı; geçmiş saat sayılmaz.
--   * Randevuyu alan kişi uygulamadaki gibi her rolün EN ESKİ aktif kaydıdır.
--   * Ölçü olarak salonun en kısa tek kişilik (usta veya çırak) hizmeti
--     kullanılır; yalnızca birleşik (usta + çırak) hizmeti olan salon "boş
--     saat yok" görünür.
--   * Müşteriye kişisel veri dönmez, müşterinin konumu saklanmaz.
--
-- 008'den sonra çalıştırılır. Tablo değiştirmez; tekrar çalıştırılabilir.
-- ============================================================

BEGIN;

CREATE OR REPLACE FUNCTION public.find_available_salons(
    p_latitude  DOUBLE PRECISION DEFAULT NULL,
    p_longitude DOUBLE PRECISION DEFAULT NULL,
    p_search    TEXT DEFAULT NULL,
    p_days      INTEGER DEFAULT 3
)
RETURNS TABLE (
    id UUID, slug TEXT, name TEXT, city TEXT, district TEXT, address TEXT,
    phone TEXT, latitude DOUBLE PRECISION, longitude DOUBLE PRECISION,
    distance_km DOUBLE PRECISION,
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
    today AS (
        SELECT (now() AT TIME ZONE 'Europe/Istanbul')::date AS day
    ),
    -- Her rolün en eski aktif kaydı (uygulamadaki BookingStaff ile aynı).
    crew AS (
        SELECT DISTINCT ON (p.salon_id, p.role)
               p.id, p.salon_id, p.role, p.working_start, p.working_end
        FROM public.staff p
        JOIN salon s ON s.id = p.salon_id
        WHERE p.is_active
        ORDER BY p.salon_id, p.role, p.created_at, p.id
    ),
    -- Rol başına en kısa tek kişilik hizmet (dakika).
    quick AS (
        SELECT v.salon_id, v.assigned_role::text AS role,
               min(v.duration_minutes) AS minutes
        FROM public.services v
        JOIN salon s ON s.id = v.salon_id
        WHERE v.is_active AND v.assigned_role <> 'both'
        GROUP BY v.salon_id, v.assigned_role
    ),
    -- Aday saatler (salonun yerel saatiyle).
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
        -- Uygulama ustası olmayan salonda randevu açmaz.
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
           (SELECT min(f.starts_at) FROM free f WHERE f.salon_id = s.id),
           (SELECT count(DISTINCT f.starts_at)::int FROM free f
            WHERE f.salon_id = s.id AND f.day = t.day),
           (SELECT min(v.price) FROM public.services v
            WHERE v.salon_id = s.id AND v.is_active)
    FROM salon s
    CROSS JOIN today t
    ORDER BY s.distance_km ASC NULLS LAST, s.name, s.id;
$$;

REVOKE ALL ON FUNCTION
    public.find_available_salons(DOUBLE PRECISION, DOUBLE PRECISION, TEXT, INTEGER)
FROM PUBLIC;
GRANT EXECUTE ON FUNCTION
    public.find_available_salons(DOUBLE PRECISION, DOUBLE PRECISION, TEXT, INTEGER)
TO anon, authenticated;

COMMIT;

-- ============================================================
-- KONTROL (elle, SQL Editor):
--   SELECT name, distance_km, next_free_at AT TIME ZONE 'Europe/Istanbul',
--          free_slots_today, min_price
--   FROM public.find_available_salons(40.99, 29.03);
--   Beklenen: yayındaki salonlar, en yakın önce; boş saati olmayan
--   salonda next_free_at boş.
-- ============================================================
