-- ============================================================
-- Kuaför Sistemi - Admin yetkisi ve yazma politikaları
-- Version: 005
--
--   * staff.is_admin + is_admin(): yönetim yetkisi (SQL Editor'den verilir).
--   * Admin: hizmet / personel / mola / katalog / katalog görseli yazabilir.
--   * Anonim kullanıcı artık personelin telefon, user_id, is_admin
--     sütunlarını okuyamaz.
--   * Eksik veri kısıtları eklenir.
--
-- Uygulama ile BİRLİKTE yayınlanmalı: eski istemci anonim olarak `phone`
-- sütununu istediği için bu dosyadan sonra personel sorgusu hata verir.
--
-- Tek transaction'dır: bir adım hata verirse hiçbir değişiklik kalmaz.
-- ============================================================

BEGIN;

-- ── Admin işareti ve yetki fonksiyonu ──────────────────────────
ALTER TABLE public.staff
    ADD COLUMN IF NOT EXISTS is_admin BOOLEAN NOT NULL DEFAULT FALSE;

CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT EXISTS (
        SELECT 1 FROM public.staff
        WHERE user_id = auth.uid() AND is_active = TRUE AND is_admin = TRUE
    );
$$;

-- Supabase yeni fonksiyonlara anon için ayrıca yetki verir; onu da kaldır.
REVOKE ALL ON FUNCTION public.is_admin() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_admin() TO authenticated;

-- ── Korumalar: yetki sütunları ─────────────────────────────────
-- user_id ve is_admin API üzerinden (anon / authenticated) değiştirilemez.
-- SECURITY INVOKER olmalı: current_user isteği yapan rolü göstermeli.
CREATE OR REPLACE FUNCTION public.protect_staff_privileges()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = public
AS $$
BEGIN
    IF current_user IN ('anon', 'authenticated') THEN
        IF TG_OP = 'INSERT' THEN
            IF NEW.is_admin OR NEW.user_id IS NOT NULL THEN
                RAISE EXCEPTION 'Yetki ve hesap bağlantısı panelden verilemez'
                    USING ERRCODE = '42501';
            END IF;
        ELSIF NEW.is_admin IS DISTINCT FROM OLD.is_admin
           OR NEW.user_id IS DISTINCT FROM OLD.user_id THEN
            RAISE EXCEPTION 'Yetki ve hesap bağlantısı panelden değiştirilemez'
                USING ERRCODE = '42501';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_staff_protect_privileges ON public.staff;
CREATE TRIGGER trg_staff_protect_privileges
    BEFORE INSERT OR UPDATE ON public.staff
    FOR EACH ROW EXECUTE FUNCTION public.protect_staff_privileges();

-- ── Korumalar: son aktif admin ─────────────────────────────────
-- "Aktif admin" = is_admin + is_active + giriş hesabı bağlı.
-- SQL Editor dahil her yerde geçerlidir: yetkiyi devretmek için önce
-- yeni admini işaretleyin.
CREATE OR REPLACE FUNCTION public.protect_last_admin()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    IF OLD.is_admin AND OLD.is_active AND OLD.user_id IS NOT NULL
       AND NOT (NEW.is_admin AND NEW.is_active) THEN
        -- İki admin aynı anda birbirini pasife alamasın.
        PERFORM pg_advisory_xact_lock(hashtext('public.staff.last_admin'));
        IF NOT EXISTS (
            SELECT 1 FROM public.staff
            WHERE id <> OLD.id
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

DROP TRIGGER IF EXISTS trg_staff_protect_last_admin ON public.staff;
CREATE TRIGGER trg_staff_protect_last_admin
    BEFORE UPDATE ON public.staff
    FOR EACH ROW EXECUTE FUNCTION public.protect_last_admin();

-- ── Anonim personel okuması: sadece gerekli sütunlar ───────────
DROP POLICY IF EXISTS "staff_public_read" ON public.staff;
CREATE POLICY "staff_public_read" ON public.staff
    FOR SELECT TO anon USING (is_active = TRUE);

-- Tablo düzeyindeki SELECT kaldırılmadan sütun kısıtı etkili olmaz.
REVOKE SELECT ON public.staff FROM anon, PUBLIC;
GRANT SELECT (
    id, name, role, avatar_url, working_start, working_end, is_active, created_at
) ON public.staff TO anon;

-- ── Admin politikaları ─────────────────────────────────────────
-- Hizmetler: silme yok (randevular hizmete bağlı), pasife alınır.
DROP POLICY IF EXISTS "services_admin_read"   ON public.services;
DROP POLICY IF EXISTS "services_admin_insert" ON public.services;
DROP POLICY IF EXISTS "services_admin_update" ON public.services;
CREATE POLICY "services_admin_read" ON public.services
    FOR SELECT TO authenticated USING (public.is_admin());
CREATE POLICY "services_admin_insert" ON public.services
    FOR INSERT TO authenticated WITH CHECK (public.is_admin());
CREATE POLICY "services_admin_update" ON public.services
    FOR UPDATE TO authenticated USING (public.is_admin()) WITH CHECK (public.is_admin());

-- Personel: silme yok (segmentler personele bağlı), pasife alınır.
-- Okuma: 003'teki "staff_staff_read_all" yeterli.
DROP POLICY IF EXISTS "staff_admin_insert" ON public.staff;
DROP POLICY IF EXISTS "staff_admin_update" ON public.staff;
CREATE POLICY "staff_admin_insert" ON public.staff
    FOR INSERT TO authenticated WITH CHECK (public.is_admin());
CREATE POLICY "staff_admin_update" ON public.staff
    FOR UPDATE TO authenticated USING (public.is_admin()) WITH CHECK (public.is_admin());

-- Molalar. Okuma: 001'deki "breaks_public_read" yeterli.
DROP POLICY IF EXISTS "breaks_admin_insert" ON public.breaks;
DROP POLICY IF EXISTS "breaks_admin_update" ON public.breaks;
DROP POLICY IF EXISTS "breaks_admin_delete" ON public.breaks;
CREATE POLICY "breaks_admin_insert" ON public.breaks
    FOR INSERT TO authenticated WITH CHECK (public.is_admin());
CREATE POLICY "breaks_admin_update" ON public.breaks
    FOR UPDATE TO authenticated USING (public.is_admin()) WITH CHECK (public.is_admin());
CREATE POLICY "breaks_admin_delete" ON public.breaks
    FOR DELETE TO authenticated USING (public.is_admin());

-- Katalog
DROP POLICY IF EXISTS "catalog_admin_read"   ON public.catalog_items;
DROP POLICY IF EXISTS "catalog_admin_insert" ON public.catalog_items;
DROP POLICY IF EXISTS "catalog_admin_update" ON public.catalog_items;
DROP POLICY IF EXISTS "catalog_admin_delete" ON public.catalog_items;
CREATE POLICY "catalog_admin_read" ON public.catalog_items
    FOR SELECT TO authenticated USING (public.is_admin());
CREATE POLICY "catalog_admin_insert" ON public.catalog_items
    FOR INSERT TO authenticated WITH CHECK (public.is_admin());
CREATE POLICY "catalog_admin_update" ON public.catalog_items
    FOR UPDATE TO authenticated USING (public.is_admin()) WITH CHECK (public.is_admin());
CREATE POLICY "catalog_admin_delete" ON public.catalog_items
    FOR DELETE TO authenticated USING (public.is_admin());

-- Katalog görselleri. Okuma: 002'deki "catalog_images_public_read" yeterli.
DROP POLICY IF EXISTS "catalog_images_admin_insert" ON storage.objects;
DROP POLICY IF EXISTS "catalog_images_admin_update" ON storage.objects;
DROP POLICY IF EXISTS "catalog_images_admin_delete" ON storage.objects;
CREATE POLICY "catalog_images_admin_insert" ON storage.objects
    FOR INSERT TO authenticated
    WITH CHECK (bucket_id = 'catalog-images' AND public.is_admin());
CREATE POLICY "catalog_images_admin_update" ON storage.objects
    FOR UPDATE TO authenticated
    USING (bucket_id = 'catalog-images' AND public.is_admin())
    WITH CHECK (bucket_id = 'catalog-images' AND public.is_admin());
CREATE POLICY "catalog_images_admin_delete" ON storage.objects
    FOR DELETE TO authenticated
    USING (bucket_id = 'catalog-images' AND public.is_admin());

-- Bucket sınırları: 5 MB, sadece JPEG / PNG / WebP. Bucket yoksa oluşturulur.
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES ('catalog-images', 'catalog-images', TRUE, 5242880,
        ARRAY['image/jpeg', 'image/png', 'image/webp'])
ON CONFLICT (id) DO UPDATE
    SET file_size_limit    = EXCLUDED.file_size_limit,
        allowed_mime_types = EXCLUDED.allowed_mime_types;

-- ── Veri kısıtları ─────────────────────────────────────────────
-- Mevcut veride aykırı satır varsa burada hata alınır (hiçbir şey değişmez).
ALTER TABLE public.services
    DROP CONSTRAINT IF EXISTS services_price_non_negative,
    ADD CONSTRAINT services_price_non_negative CHECK (price >= 0),
    DROP CONSTRAINT IF EXISTS services_apprentice_shorter_than_total,
    ADD CONSTRAINT services_apprentice_shorter_than_total CHECK (
        apprentice_duration_minutes IS NULL
        OR apprentice_duration_minutes < duration_minutes
    );

ALTER TABLE public.catalog_items
    DROP CONSTRAINT IF EXISTS catalog_price_non_negative,
    ADD CONSTRAINT catalog_price_non_negative CHECK (price IS NULL OR price >= 0);

ALTER TABLE public.breaks
    DROP CONSTRAINT IF EXISTS breaks_day_of_week_range,
    ADD CONSTRAINT breaks_day_of_week_range CHECK (
        day_of_week IS NULL OR day_of_week BETWEEN 1 AND 7
    );

COMMIT;

-- ============================================================
-- KURULUM SONRASI (elle, SQL Editor):
--   Yönetici olacak personeli işaretleyin (önce user_id bağlanmış olmalı):
--     UPDATE public.staff SET is_admin = TRUE WHERE id = '<staff-id>';
-- ============================================================
