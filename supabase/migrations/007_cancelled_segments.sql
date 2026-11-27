-- ============================================================
-- Kuaför Sistemi - İptal edilen randevunun saati yeniden alınabilsin
-- Version: 007
--
-- Önce: iptal yalnızca appointments.status'u değiştiriyordu. Segmentler
-- çakışma kısıtında kaldığı için saat müşteriye boş görünüyor, randevu
-- alınırken veritabanı reddediyordu.
--
-- Sonra:
--   * appointment_segments.is_cancelled randevu durumunu izler (tetikleyici).
--   * Çakışma kısıtı yalnızca iptal olmayan segmentlere uygulanır.
--   * İptali geri alma, saat bu arada dolmuşsa reddedilir (23P01).
--
-- 006'dan sonra çalıştırılır. Tek transaction'dır, tekrar çalıştırılabilir.
-- book_appointment() ve get_busy_ranges() değişmez.
-- ============================================================

BEGIN;

-- Aktarım sürerken randevu eklenmesin / durumu değişmesin. Sıra
-- book_appointment() ile aynı: önce appointments, sonra segmentler.
LOCK TABLE public.appointments IN SHARE ROW EXCLUSIVE MODE;

ALTER TABLE public.appointment_segments
    ADD COLUMN IF NOT EXISTS is_cancelled BOOLEAN NOT NULL DEFAULT FALSE;

-- ── Segment yazılırken işaret randevudan okunur ────────────────
-- Elle verilen değer yok sayılır.
CREATE OR REPLACE FUNCTION public.set_segment_cancelled()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    -- FOR SHARE: aynı anda yapılan durum değişikliği beklenir.
    SELECT a.status = 'cancelled' INTO NEW.is_cancelled
    FROM public.appointments a
    WHERE a.id = NEW.appointment_id
    FOR SHARE;
    -- Randevu yoksa yabancı anahtar hata verir.
    NEW.is_cancelled := coalesce(NEW.is_cancelled, FALSE);
    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.set_segment_cancelled() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_segments_set_cancelled ON public.appointment_segments;
CREATE TRIGGER trg_segments_set_cancelled
    BEFORE INSERT OR UPDATE ON public.appointment_segments
    FOR EACH ROW EXECUTE FUNCTION public.set_segment_cancelled();

-- ── Randevu iptal edilince / iptal geri alınınca ───────────────
-- SECURITY DEFINER: personelin segmentleri güncelleme yetkisi yok.
CREATE OR REPLACE FUNCTION public.sync_segments_cancelled()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    UPDATE public.appointment_segments
    SET is_cancelled = (NEW.status = 'cancelled')
    WHERE appointment_id = NEW.id;
    RETURN NULL;
END;
$$;

REVOKE ALL ON FUNCTION public.sync_segments_cancelled() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_appointments_sync_cancelled ON public.appointments;
CREATE TRIGGER trg_appointments_sync_cancelled
    AFTER UPDATE OF status ON public.appointments
    FOR EACH ROW
    WHEN ((OLD.status = 'cancelled') IS DISTINCT FROM (NEW.status = 'cancelled'))
    EXECUTE FUNCTION public.sync_segments_cancelled();

-- ── Mevcut iptaller ────────────────────────────────────────────
UPDATE public.appointment_segments s
SET is_cancelled = TRUE
FROM public.appointments a
WHERE a.id = s.appointment_id
  AND a.status = 'cancelled'
  AND NOT s.is_cancelled;

-- ── Çakışma kısıtı: iptal olmayanlar ───────────────────────────
-- 001'deki kısıtın adı otomatik verildiği için türüne göre bulunur.
DO $$
DECLARE
    c RECORD;
BEGIN
    FOR c IN
        SELECT conname FROM pg_constraint
        WHERE conrelid = 'public.appointment_segments'::regclass
          AND contype = 'x'
    LOOP
        EXECUTE format('ALTER TABLE public.appointment_segments DROP CONSTRAINT %I', c.conname);
    END LOOP;
END;
$$;

ALTER TABLE public.appointment_segments
    ADD CONSTRAINT appointment_segments_no_overlap
    EXCLUDE USING GIST (
        staff_id WITH =,
        tstzrange(starts_at, ends_at, '[)') WITH &&
    ) WHERE (NOT is_cancelled);

COMMIT;
