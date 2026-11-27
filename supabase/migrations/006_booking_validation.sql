-- ============================================================
-- Kuaför Sistemi - Randevu doğrulaması ve personel hizmet okuması
-- Version: 006
--
--   * book_appointment(): mola ve "Dolu" bloklarıyla çakışmayı reddeder;
--     birleşik hizmette çırak → usta sırasını, bitişikliği ve süreleri
--     sunucuda doğrular.
--   * Personel pasif hizmetleri de okuyabilir (günlük akışta eski
--     randevuların hizmet adı boş kalmasın).
--
-- 003 ve 005'ten sonra çalıştırılır. Tek transaction'dır.
-- get_busy_ranges() değişmez.
-- ============================================================

BEGIN;

-- ── Personel: tüm hizmetleri okuma ─────────────────────────────
DROP POLICY IF EXISTS "services_staff_read" ON public.services;
CREATE POLICY "services_staff_read" ON public.services
    FOR SELECT TO authenticated USING (public.is_staff());

-- ── Müşteri tarafı: randevu oluşturma (yeni sürüm) ─────────────
-- p_segments: [{"staff_id": "...", "starts_at": "...", "ends_at": "..."}, ...]
-- Fiyat ve süreler services tablosundan okunur; istemcinin gönderdiği
-- saatler bu değerlere uymak zorundadır.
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
    -- Hizmet
    SELECT * INTO v_service FROM public.services
    WHERE id = p_service_id AND is_active = TRUE;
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
        WHERE id = v_seg.staff_id AND is_active = TRUE;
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
