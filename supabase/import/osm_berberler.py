"""OpenStreetMap berber / kuaför kayıtlarını rehber salonu olarak aktarır.

Kullanım:
  1. Overpass'tan Türkiye verisini indir (JSON, `out tags center;`):
       [out:json][timeout:180];
       area["ISO3166-1"="TR"][admin_level=2]->.tr;
       nwr["shop"~"^(hairdresser|barber)$"](area.tr);
       out tags center;
  2. python -I osm_berberler.py <indirilen.json> <cikti-klasoru>
  3. Klasördeki parca-*.sql dosyalarını sırayla Supabase'de çalıştır
     (011_directory_salons.sql uygulanmış olmalı).

Tekrar çalıştırılabilir: osm_ref ile günceller, katılan salonlara dokunmaz.
Adı olmayan kayıtlar alınmaz. Veri ODbL lisanslıdır; uygulama kaynağı yazar.
"""

import json
import pathlib
import sys

BATCH = 1500


def sql_text(value):
    if value is None:
        return "NULL"
    return "'" + value.replace("'", "''") + "'"


def clean(value, limit):
    if value is None:
        return None
    value = " ".join(str(value).split())
    return value[:limit] if value else None


def row(element):
    tags = element.get("tags", {})
    name = clean(tags.get("name"), 80)
    if not name:
        return None

    lat = element.get("lat", element.get("center", {}).get("lat"))
    lon = element.get("lon", element.get("center", {}).get("lon"))
    if lat is None or lon is None:
        return None

    kind = {"node": "n", "way": "w", "relation": "r"}[element["type"]]
    ref = f"{kind}{element['id']}"

    street = " ".join(
        part for part in (tags.get("addr:street"), tags.get("addr:housenumber"))
        if part
    )
    address = ", ".join(
        part for part in (tags.get("addr:neighbourhood")
                          or tags.get("addr:suburb"), street)
        if part
    )
    district = tags.get("addr:district")
    city = tags.get("addr:city") or tags.get("addr:province")
    if district and city and district == city:
        district = None

    return {
        "slug": f"osm-{ref}",
        "osm_ref": ref,
        "name": name,
        "city": clean(city, 80),
        "district": clean(district, 80),
        "address": clean(address, 200),
        "phone": clean(tags.get("phone") or tags.get("contact:phone"), 40),
        "opening_hours": clean(tags.get("opening_hours"), 255),
        "lat": round(float(lat), 7),
        "lon": round(float(lon), 7),
    }


def to_sql(rows):
    values = ",\n".join(
        "({slug}, {name}, {city}, {district}, {address}, {phone}, {lat}, {lon}, "
        "TRUE, 'osm', FALSE, {osm_ref}, {opening_hours})".format(
            slug=sql_text(r["slug"]), name=sql_text(r["name"]),
            city=sql_text(r["city"]), district=sql_text(r["district"]),
            address=sql_text(r["address"]), phone=sql_text(r["phone"]),
            lat=r["lat"], lon=r["lon"], osm_ref=sql_text(r["osm_ref"]),
            opening_hours=sql_text(r["opening_hours"]),
        )
        for r in rows
    )
    return (
        "INSERT INTO public.salons (slug, name, city, district, address, phone, "
        "latitude, longitude, is_published, source, booking_enabled, osm_ref, "
        "opening_hours)\nVALUES\n" + values + "\n"
        "ON CONFLICT (osm_ref) DO UPDATE SET\n"
        "    name = EXCLUDED.name, city = EXCLUDED.city,\n"
        "    district = EXCLUDED.district, address = EXCLUDED.address,\n"
        "    phone = EXCLUDED.phone, latitude = EXCLUDED.latitude,\n"
        "    longitude = EXCLUDED.longitude,\n"
        "    opening_hours = EXCLUDED.opening_hours\n"
        "WHERE salons.source = 'osm';\n"
    )


def main():
    source, target = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
    data = json.loads(source.read_text(encoding="utf-8"))
    rows = [r for r in (row(e) for e in data["elements"]) if r]
    # Aynı nesne iki kez gelirse bir kez yaz.
    rows = list({r["osm_ref"]: r for r in rows}.values())

    target.mkdir(parents=True, exist_ok=True)
    for old in target.glob("parca-*.sql"):
        old.unlink()
    for index in range(0, len(rows), BATCH):
        part = target / f"parca-{index // BATCH + 1:02d}.sql"
        part.write_text(to_sql(rows[index:index + BATCH]), encoding="utf-8")

    skipped = len(data["elements"]) - len(rows)
    print(f"{len(rows)} salon, {skipped} kayıt atlandı (adsız veya konumsuz)")


if __name__ == "__main__":
    main()
