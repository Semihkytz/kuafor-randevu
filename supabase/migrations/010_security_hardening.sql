-- ============================================================
-- Kuaför Sistemi - Güvenlik denetimi düzeltmeleri
-- Version: 010
--
--   * handle_updated_at() ve search_fold() sabit search_path ile çalışır
--     (Supabase denetimi: function_search_path_mutable).
--   * is_staff() artık anonim kullanıcıya açık değil; politikalarda yalnızca
--     giriş yapmış kullanıcı için kullanılıyor (008 sonrası).
--
-- Bilerek açık kalanlar (denetim "SECURITY DEFINER çağrılabilir" der):
-- find_salons, find_available_salons, get_salon*, get_staff_breaks,
-- get_busy_ranges, book_appointment. Müşteri tarafı yalnızca bunlarla çalışır;
-- her biri yalnızca yayındaki salonun kişisel olmayan verisini döner veya
-- doğrulama yapar.
--
-- 009'dan sonra çalıştırılır; tekrar çalıştırılabilir.
-- ============================================================

BEGIN;

ALTER FUNCTION public.handle_updated_at() SET search_path = public;
ALTER FUNCTION public.search_fold(TEXT) SET search_path = public;

REVOKE ALL ON FUNCTION public.is_staff() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_staff() TO authenticated;

COMMIT;
