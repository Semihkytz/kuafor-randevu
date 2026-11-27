-- ============================================================
-- OpenStreetMap berber / kuaför rehberi aktarımı (Türkiye)
--
-- Veritabanı veriyi Overpass API'den kendisi çeker; büyük veriyi
-- istemciden göndermek gerekmez. osm_berberler.py ile aynı kurallar:
--   * adı veya konumu olmayan kayıt alınmaz,
--   * rehber salonu: yayında, randevusu kapalı (booking_enabled = FALSE),
--   * osm_ref ile güncellenir; katılan ('app') salonlara dokunulmaz.
-- Veri ODbL lisanslıdır; uygulama "© OpenStreetMap katkıcıları" yazar.
--
-- 011'den sonra çalıştırılır; tekrar çalıştırılabilir (veriyi tazeler).
-- İstek için geçici olarak `http` eklentisi açılır ve sonda kaldırılır.
-- ============================================================

CREATE EXTENSION IF NOT EXISTS http WITH SCHEMA extensions;
SELECT extensions.http_set_curlopt('CURLOPT_TIMEOUT', '300');

DROP TABLE IF EXISTS pg_temp.osm_response;
CREATE TEMP TABLE osm_response (body JSONB);

-- İstek başarısızsa hata verir; hiçbir kayıt değişmez.
DO $$
DECLARE
    r extensions.http_response;
BEGIN
    SELECT * INTO r FROM extensions.http_post(
        'https://overpass-api.de/api/interpreter',
        'data=' || extensions.urlencode(
            '[out:json][timeout:180];'
            'area["ISO3166-1"="TR"][admin_level=2]->.tr;'
            'nwr["shop"~"^(hairdresser|barber)$"](area.tr);'
            'out tags center;'),
        'application/x-www-form-urlencoded');
    IF r.status <> 200 THEN
        RAISE EXCEPTION 'Overpass yanıtı %: tekrar deneyin', r.status;
    END IF;
    INSERT INTO osm_response VALUES (r.content::jsonb);
END;
$$;

WITH element AS (
    SELECT e FROM osm_response, jsonb_array_elements(body->'elements') AS e
),
raw AS (
    SELECT
        left(e->>'type', 1) || (e->>'id') AS ref,
        left(btrim(regexp_replace(e->'tags'->>'name', '\s+', ' ', 'g')), 80) AS name,
        coalesce((e->>'lat')::float8, (e->'center'->>'lat')::float8) AS lat,
        coalesce((e->>'lon')::float8, (e->'center'->>'lon')::float8) AS lon,
        e->'tags' AS t
    FROM element
),
cleaned AS (
    SELECT DISTINCT ON (ref)
        ref, name, lat, lon,
        left(coalesce(t->>'addr:city', t->>'addr:province'), 80) AS city,
        left(nullif(t->>'addr:district', coalesce(t->>'addr:city', t->>'addr:province')), 80) AS district,
        left(nullif(concat_ws(', ',
            coalesce(t->>'addr:neighbourhood', t->>'addr:suburb'),
            nullif(concat_ws(' ', t->>'addr:street', t->>'addr:housenumber'), '')), ''), 200) AS address,
        left(coalesce(t->>'phone', t->>'contact:phone'), 40) AS phone,
        left(t->>'opening_hours', 255) AS opening_hours
    FROM raw
    WHERE nullif(name, '') IS NOT NULL AND lat IS NOT NULL AND lon IS NOT NULL
    ORDER BY ref
)
INSERT INTO public.salons (slug, name, city, district, address, phone,
    latitude, longitude, is_published, source, booking_enabled, osm_ref,
    opening_hours)
SELECT 'osm-' || ref, name, city, district, address, phone,
       round(lat::numeric, 7), round(lon::numeric, 7),
       TRUE, 'osm', FALSE, ref, opening_hours
FROM cleaned
ON CONFLICT (osm_ref) DO UPDATE SET
    name = EXCLUDED.name, city = EXCLUDED.city,
    district = EXCLUDED.district, address = EXCLUDED.address,
    phone = EXCLUDED.phone, latitude = EXCLUDED.latitude,
    longitude = EXCLUDED.longitude,
    opening_hours = EXCLUDED.opening_hours
WHERE salons.source = 'osm';

DROP TABLE IF EXISTS pg_temp.osm_response;
DROP EXTENSION IF EXISTS http;

SELECT count(*) FILTER (WHERE source = 'osm') AS rehber_salon,
       count(*) FILTER (WHERE source = 'app') AS katilan_salon
FROM public.salons;
