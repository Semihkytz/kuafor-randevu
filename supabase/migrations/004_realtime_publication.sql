-- ============================================================
-- Kuaför Sistemi - Realtime yayını
-- Version: 004
--
-- 001 REPLICA IDENTITY ayarlıyordu ama tabloları supabase_realtime
-- yayınına eklemiyordu; bu yüzden dashboard canlı güncelleme almıyordu.
-- Realtime RLS'e uyar: değişiklikleri sadece is_staff() olan kullanıcılar görür.
-- Tekrar çalıştırılabilir (idempotent).
-- ============================================================

DO $$
DECLARE
    t TEXT;
BEGIN
    FOREACH t IN ARRAY ARRAY['appointments', 'appointment_segments', 'blocked_slots'] LOOP
        IF NOT EXISTS (
            SELECT 1 FROM pg_publication_tables
            WHERE pubname = 'supabase_realtime'
              AND schemaname = 'public'
              AND tablename = t
        ) THEN
            EXECUTE format('ALTER PUBLICATION supabase_realtime ADD TABLE public.%I', t);
        END IF;
    END LOOP;
END;
$$;
