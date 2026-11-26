-- ============================================================
-- Kuaför Sistemi - RLS Sıkılaştırma
-- Version: 003
--
-- Önce: anonim kullanıcılar tüm randevuları (müşteri adı/telefonu dahil)
-- okuyabiliyor, "dolu" blokları ekleyip silebiliyordu. Dashboard'daki
-- durum güncellemesi ise RLS yüzünden hiç çalışmıyordu.
--
-- Sonra:
--   * Personel, Supabase Auth ile giriş yapar; staff.user_id ile eşleşir.
--   * Randevu / segment / blok tablolarına doğrudan erişim sadece personelde.
--   * Müşteri tarafı iki SECURITY DEFINER fonksiyon kullanır:
--       get_busy_ranges()  → sadece dolu zaman aralıkları (kişisel veri yok)
--       book_appointment() → doğrulamalı, atomik randevu oluşturma
-- ============================================================

-- ── Personel ↔ Auth kullanıcısı eşleşmesi ──────────────────────
ALTER TABLE public.staff
    ADD COLUMN IF NOT EXISTS user_id UUID UNIQUE REFERENCES auth.users(id) ON DELETE SET NULL;

CREATE OR REPLACE FUNCTION public.is_staff()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT EXISTS (
        SELECT 1 FROM public.staff
        WHERE user_id = auth.uid() AND is_active = TRUE
    );
$$;

REVOKE ALL ON FUNCTION public.is_staff() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.is_staff() TO anon, authenticated;

-- ── Eski, fazla açık politikaları kaldır ───────────────────────
DROP POLICY IF EXISTS "appointments_public_insert" ON public.appointments;
DROP POLICY IF EXISTS "appointments_public_read"   ON public.appointments;
DROP POLICY IF EXISTS "segments_public_read"       ON public.appointment_segments;
DROP POLICY IF EXISTS "segments_public_insert"     ON public.appointment_segments;
DROP POLICY IF EXISTS "blocked_public_read"        ON public.blocked_slots;
DROP POLICY IF EXISTS "blocked_public_insert"      ON public.blocked_slots;
DROP POLICY IF EXISTS "blocked_public_delete"      ON public.blocked_slots;

-- ── Personel politikaları ──────────────────────────────────────
CREATE POLICY "appointments_staff_read" ON public.appointments
    FOR SELECT TO authenticated USING (public.is_staff());
CREATE POLICY "appointments_staff_update" ON public.appointments
    FOR UPDATE TO authenticated USING (public.is_staff()) WITH CHECK (public.is_staff());

CREATE POLICY "segments_staff_read" ON public.appointment_segments
    FOR SELECT TO authenticated USING (public.is_staff());

CREATE POLICY "blocked_staff_all" ON public.blocked_slots
    FOR ALL TO authenticated USING (public.is_staff()) WITH CHECK (public.is_staff());

-- Personel pasif personeli de görebilsin (dashboard segmentlerindeki isimler için)
CREATE POLICY "staff_staff_read_all" ON public.staff
    FOR SELECT TO authenticated USING (public.is_staff());

-- ── Müşteri tarafı: dolu aralıklar ─────────────────────────────
CREATE OR REPLACE FUNCTION public.get_busy_ranges(
    p_staff_id  UUID,
    p_day_start TIMESTAMPTZ,
    p_day_end   TIMESTAMPTZ
)
RETURNS TABLE (starts_at TIMESTAMPTZ, ends_at TIMESTAMPTZ)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT r.starts_at, r.ends_at FROM (
        SELECT s.starts_at, s.ends_at
        FROM public.appointment_segments s
        JOIN public.appointments a ON a.id = s.appointment_id
        WHERE s.staff_id = p_staff_id
          AND a.status <> 'cancelled'
          AND s.starts_at < p_day_end
          AND s.ends_at   > p_day_start
        UNION ALL
        SELECT b.starts_at, b.ends_at
        FROM public.blocked_slots b
        WHERE b.staff_id = p_staff_id
          AND b.starts_at < p_day_end
          AND b.ends_at   > p_day_start
    ) r
    -- Tek seferde en fazla 2 günlük aralık sorgulanabilsin
    WHERE p_day_end - p_day_start <= INTERVAL '2 days';
$$;

REVOKE ALL ON FUNCTION public.get_busy_ranges(UUID, TIMESTAMPTZ, TIMESTAMPTZ) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_busy_ranges(UUID, TIMESTAMPTZ, TIMESTAMPTZ) TO anon, authenticated;

-- ── Müşteri tarafı: randevu oluşturma ──────────────────────────
-- p_segments: [{"staff_id": "...", "starts_at": "...", "ends_at": "..."}, ...]
-- Fiyat istemciden alınmaz; services tablosundan okunur.
-- Çakışma olursa appointment_segments üzerindeki GiST exclusion hata fırlatır
-- ve tüm işlem geri alınır (yarım randevu kalmaz).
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
    v_service   public.services%ROWTYPE;
    v_appt_id   UUID;
    v_seg       JSONB;
    v_staff     public.staff%ROWTYPE;
    v_start     TIMESTAMPTZ;
    v_end       TIMESTAMPTZ;
    v_total_min INTEGER := 0;
    v_count     INTEGER;
    v_result    JSONB;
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

    FOR v_seg IN SELECT * FROM jsonb_array_elements(p_segments) LOOP
        v_start := (v_seg->>'starts_at')::timestamptz;
        v_end   := (v_seg->>'ends_at')::timestamptz;

        SELECT * INTO v_staff FROM public.staff
        WHERE id = (v_seg->>'staff_id')::uuid AND is_active = TRUE;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'Personel bulunamadı' USING ERRCODE = 'P0001';
        END IF;

        IF v_start < now() THEN
            RAISE EXCEPTION 'Geçmiş bir saate randevu alınamaz' USING ERRCODE = 'P0001';
        END IF;
        IF v_start > now() + INTERVAL '90 days' THEN
            RAISE EXCEPTION 'En fazla 90 gün sonrasına randevu alınabilir' USING ERRCODE = 'P0001';
        END IF;

        -- Rol uyumu: 'both' için biri çırak biri usta olmalı
        IF v_service.assigned_role <> 'both'
           AND v_staff.role::text <> v_service.assigned_role::text THEN
            RAISE EXCEPTION 'Personel rolü hizmete uymuyor' USING ERRCODE = 'P0001';
        END IF;

        -- Mesai saatleri içinde mi (salon saat dilimi: Europe/Istanbul)
        IF (v_start AT TIME ZONE 'Europe/Istanbul')::time < v_staff.working_start
           OR (v_end AT TIME ZONE 'Europe/Istanbul')::time > v_staff.working_end
           OR (v_start AT TIME ZONE 'Europe/Istanbul')::date <> (v_end AT TIME ZONE 'Europe/Istanbul')::date THEN
            RAISE EXCEPTION 'Mesai saatleri dışında' USING ERRCODE = 'P0001';
        END IF;

        v_total_min := v_total_min + (extract(epoch FROM (v_end - v_start)) / 60)::int;

        INSERT INTO public.appointment_segments (appointment_id, staff_id, starts_at, ends_at)
        VALUES (v_appt_id, v_staff.id, v_start, v_end);
    END LOOP;

    IF v_total_min <> v_service.duration_minutes THEN
        RAISE EXCEPTION 'Süre hizmetle uyuşmuyor' USING ERRCODE = 'P0001';
    END IF;

    IF v_service.assigned_role = 'both' AND (
        SELECT count(DISTINCT st.role) FROM public.appointment_segments s
        JOIN public.staff st ON st.id = s.staff_id
        WHERE s.appointment_id = v_appt_id
    ) <> 2 THEN
        RAISE EXCEPTION 'Birleşik hizmet usta ve çırak gerektirir' USING ERRCODE = 'P0001';
    END IF;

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

-- ============================================================
-- KURULUM SONRASI (elle):
--   1. Supabase Dashboard → Authentication → Users → "Add user"
--      ile her usta için e-posta/şifre oluştur.
--   2. Kullanıcıyı personel kaydına bağla:
--        UPDATE public.staff SET user_id = '<auth-user-uuid>' WHERE name = 'Usta Adı';
--   3. Authentication → Providers → Email → "Allow new users to sign up" KAPALI olsun.
-- ============================================================
