-- ============================================================
-- Kuaför Sistemi - Sahte / toplu randevuya karşı koruma
-- Version: 013
--
--   * Telefon zorunlu ve Türkiye cep numarası olmalı; "05XXXXXXXXX"
--     biçiminde saklanır (normalize_tr_mobile).
--   * Aynı telefonla günde (İstanbul saatiyle) en fazla 2 randevu
--     alınır; iptal edilenler sayılmaz.
--   * Aynı salonda bitmemiş (bekleyen / onaylı) bir randevusu olan telefon
--     o salondan yeni randevu alamaz.
--   * Aynı telefonun eşzamanlı istekleri sırayla işlenir (advisory lock).
--   * Diğer kurallar 008'deki book_appointment() ile aynı.
--
-- 012'den sonra çalıştırılır; tekrar çalıştırılabilir.
-- ============================================================

BEGIN;

-- "0532 123 45 67", "+90 532 1234567", "5321234567" → "05321234567";
-- cep numarası değilse NULL.
CREATE OR REPLACE FUNCTION public.normalize_tr_mobile(p_phone TEXT)
RETURNS TEXT
LANGUAGE sql
IMMUTABLE
SET search_path = public
AS $$
    SELECT CASE WHEN d ~ '^5[0-9]{9}$' THEN '0' || d END
    FROM (
        SELECT regexp_replace(
                   regexp_replace(coalesce(p_phone, ''), '[^0-9]', '', 'g'),
                   '^(90|0)', '') AS d
    ) x;
$$;

CREATE INDEX IF NOT EXISTS idx_appointments_phone_created
    ON public.appointments(customer_phone, created_at);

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
    -- Kötüye kullanım sınırları
    c_daily_limit   CONSTANT INTEGER := 2;

    v_service       public.services%ROWTYPE;
    v_phone         TEXT;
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
    -- Hizmet (yayındaki, randevusu açık bir salonun)
    SELECT v.* INTO v_service
    FROM public.services v
    JOIN public.salons s ON s.id = v.salon_id
        AND s.is_published AND s.booking_enabled
    WHERE v.id = p_service_id AND v.is_active = TRUE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Hizmet bulunamadı' USING ERRCODE = 'P0001';
    END IF;

    -- Müşteri bilgisi
    p_customer_name := btrim(coalesce(p_customer_name, ''));
    IF length(p_customer_name) < 2 OR length(p_customer_name) > 80 THEN
        RAISE EXCEPTION 'Geçersiz müşteri adı' USING ERRCODE = 'P0001';
    END IF;
    v_phone := public.normalize_tr_mobile(p_customer_phone);
    IF v_phone IS NULL THEN
        RAISE EXCEPTION 'Geçerli bir cep telefonu girin (05xx xxx xx xx)'
            USING ERRCODE = 'P0001';
    END IF;
    IF p_notes IS NOT NULL AND length(p_notes) > 500 THEN
        RAISE EXCEPTION 'Not çok uzun' USING ERRCODE = 'P0001';
    END IF;

    -- Aynı telefonun eşzamanlı istekleri sınırı birlikte aşamasın.
    PERFORM pg_advisory_xact_lock(hashtext('book_appointment:' || v_phone));

    IF (SELECT count(*) FROM public.appointments a
        WHERE a.customer_phone = v_phone
          AND a.status <> 'cancelled'
          AND a.created_at >= (date_trunc('day', now() AT TIME ZONE 'Europe/Istanbul')
                               AT TIME ZONE 'Europe/Istanbul')
       ) >= c_daily_limit THEN
        RAISE EXCEPTION 'Bu telefonla bugün en fazla % randevu alınabilir', c_daily_limit
            USING ERRCODE = 'P0001';
    END IF;

    IF EXISTS (
        SELECT 1 FROM public.appointments a
        JOIN public.services v ON v.id = a.service_id
        JOIN public.appointment_segments g ON g.appointment_id = a.id
        WHERE a.customer_phone = v_phone
          AND v.salon_id = v_service.salon_id
          AND a.status IN ('pending', 'confirmed')
          AND g.ends_at > now()
    ) THEN
        RAISE EXCEPTION 'Bu salonda zaten bekleyen bir randevunuz var'
            USING ERRCODE = 'P0001';
    END IF;

    -- Segment sayısı hizmet tipine uymalı
    v_count := jsonb_array_length(coalesce(p_segments, '[]'::jsonb));
    IF (v_service.assigned_role = 'both' AND v_count <> 2)
       OR (v_service.assigned_role <> 'both' AND v_count <> 1) THEN
        RAISE EXCEPTION 'Geçersiz segment sayısı' USING ERRCODE = 'P0001';
    END IF;

    INSERT INTO public.appointments (service_id, customer_name, customer_phone, notes, status, total_price)
    VALUES (p_service_id, p_customer_name, v_phone, nullif(btrim(p_notes), ''),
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

        v_local_start := v_seg.starts_at AT TIME ZONE 'Europe/Istanbul';
        v_local_end   := v_seg.ends_at   AT TIME ZONE 'Europe/Istanbul';

        IF v_local_start::date <> v_local_end::date
           OR v_local_start::time < v_staff.working_start
           OR v_local_end::time > v_staff.working_end THEN
            RAISE EXCEPTION 'Mesai saatleri dışında' USING ERRCODE = 'P0001';
        END IF;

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
