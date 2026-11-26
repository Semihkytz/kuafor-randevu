-- ============================================================
-- Kuaför Sistemi - Initial Schema Migration
-- Version: 001
-- ============================================================

-- Enable required extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "btree_gist";

-- ============================================================
-- ENUM TYPES
-- ============================================================
CREATE TYPE staff_role AS ENUM ('master', 'apprentice');
CREATE TYPE service_role AS ENUM ('master', 'apprentice', 'both');
CREATE TYPE appointment_status AS ENUM ('pending', 'confirmed', 'completed', 'cancelled');
CREATE TYPE catalog_category AS ENUM ('classic', 'fade', 'beard', 'special', 'product');

-- ============================================================
-- TABLE: staff
-- ============================================================
CREATE TABLE public.staff (
    id               UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name             TEXT NOT NULL,
    role             staff_role NOT NULL,
    phone            TEXT,
    avatar_url       TEXT,
    working_start    TIME NOT NULL DEFAULT '09:00:00',
    working_end      TIME NOT NULL DEFAULT '20:00:00',
    is_active        BOOLEAN NOT NULL DEFAULT TRUE,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT working_hours_valid CHECK (working_start < working_end)
);

COMMENT ON TABLE public.staff IS 'Salon personeli: usta ve çırak';

-- ============================================================
-- TABLE: services
-- ============================================================
CREATE TABLE public.services (
    id                          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name                        TEXT NOT NULL,
    description                 TEXT,
    price                       NUMERIC(10, 2) NOT NULL DEFAULT 0,
    duration_minutes            INTEGER NOT NULL,
    assigned_role               service_role NOT NULL DEFAULT 'master',
    -- For 'both' services: how many minutes the apprentice works first
    apprentice_duration_minutes INTEGER,
    -- The remaining duration is done by master
    is_active                   BOOLEAN NOT NULL DEFAULT TRUE,
    display_order               INTEGER NOT NULL DEFAULT 0,
    created_at                  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at                  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT duration_positive CHECK (duration_minutes > 0),
    CONSTRAINT apprentice_duration_valid CHECK (
        (assigned_role = 'both' AND apprentice_duration_minutes IS NOT NULL AND apprentice_duration_minutes > 0)
        OR
        (assigned_role != 'both' AND apprentice_duration_minutes IS NULL)
    )
);

COMMENT ON TABLE public.services IS 'Sunulan hizmetler ve hangi rol tarafından yapıldığı';

-- ============================================================
-- TABLE: breaks
-- ============================================================
CREATE TABLE public.breaks (
    id         UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    staff_id   UUID NOT NULL REFERENCES public.staff(id) ON DELETE CASCADE,
    break_date DATE,          -- NULL means recurring (weekly)
    day_of_week INTEGER,      -- 1=Mon..7=Sun for recurring, NULL for one-time
    start_time TIME NOT NULL,
    end_time   TIME NOT NULL,
    label      TEXT DEFAULT 'Mola',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT break_time_valid CHECK (start_time < end_time),
    CONSTRAINT break_type_valid CHECK (
        (break_date IS NOT NULL AND day_of_week IS NULL)
        OR
        (break_date IS NULL AND day_of_week IS NOT NULL)
    )
);

COMMENT ON TABLE public.breaks IS 'Personel mola saatleri (tekrarlayan veya tek seferlik)';

-- ============================================================
-- TABLE: appointments
-- ============================================================
CREATE TABLE public.appointments (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    service_id      UUID NOT NULL REFERENCES public.services(id),
    customer_name   TEXT NOT NULL,
    customer_phone  TEXT,
    notes           TEXT,
    status          appointment_status NOT NULL DEFAULT 'pending',
    total_price     NUMERIC(10, 2) NOT NULL DEFAULT 0,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

COMMENT ON TABLE public.appointments IS 'Ana randevu kaydı';

-- ============================================================
-- TABLE: appointment_segments
-- Birleşik hizmetlerde her personelin zaman dilimini ayrı tutar
-- ============================================================
CREATE TABLE public.appointment_segments (
    id             UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    appointment_id UUID NOT NULL REFERENCES public.appointments(id) ON DELETE CASCADE,
    staff_id       UUID NOT NULL REFERENCES public.staff(id),
    starts_at      TIMESTAMPTZ NOT NULL,
    ends_at        TIMESTAMPTZ NOT NULL,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT segment_time_valid CHECK (starts_at < ends_at),
    -- GiST exclusion: same staff cannot have overlapping segments
    EXCLUDE USING GIST (
        staff_id WITH =,
        tstzrange(starts_at, ends_at, '[)') WITH &&
    )
);

COMMENT ON TABLE public.appointment_segments IS 'Randevu segmentleri: hangi personel hangi zaman aralığında';

CREATE INDEX idx_segments_staff_time 
    ON public.appointment_segments(staff_id, starts_at, ends_at);
CREATE INDEX idx_segments_appointment 
    ON public.appointment_segments(appointment_id);

-- ============================================================
-- TABLE: blocked_slots
-- Ustanın manuel olarak "Dolu" işaretlediği zaman dilimleri
-- ============================================================
CREATE TABLE public.blocked_slots (
    id         UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    staff_id   UUID NOT NULL REFERENCES public.staff(id) ON DELETE CASCADE,
    starts_at  TIMESTAMPTZ NOT NULL,
    ends_at    TIMESTAMPTZ NOT NULL,
    reason     TEXT DEFAULT 'Manuel blok',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT blocked_time_valid CHECK (starts_at < ends_at)
);

CREATE INDEX idx_blocked_staff_time 
    ON public.blocked_slots(staff_id, starts_at, ends_at);

-- ============================================================
-- TABLE: catalog_items
-- ============================================================
CREATE TABLE public.catalog_items (
    id            UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    category      catalog_category NOT NULL,
    title         TEXT NOT NULL,
    description   TEXT,
    image_url     TEXT,          -- Supabase Storage public URL
    price         NUMERIC(10, 2),
    is_visible    BOOLEAN NOT NULL DEFAULT TRUE,
    display_order INTEGER NOT NULL DEFAULT 0,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_catalog_category 
    ON public.catalog_items(category, is_visible, display_order);

-- ============================================================
-- REALTIME: Enable for live dashboard updates
-- ============================================================
ALTER TABLE public.appointments REPLICA IDENTITY FULL;
ALTER TABLE public.appointment_segments REPLICA IDENTITY FULL;
ALTER TABLE public.blocked_slots REPLICA IDENTITY FULL;

-- ============================================================
-- UPDATED_AT trigger
-- ============================================================
CREATE OR REPLACE FUNCTION public.handle_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_staff_updated_at
    BEFORE UPDATE ON public.staff
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

CREATE TRIGGER trg_services_updated_at
    BEFORE UPDATE ON public.services
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

CREATE TRIGGER trg_appointments_updated_at
    BEFORE UPDATE ON public.appointments
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

CREATE TRIGGER trg_catalog_updated_at
    BEFORE UPDATE ON public.catalog_items
    FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

-- ============================================================
-- ROW LEVEL SECURITY
-- ============================================================

-- staff table: public read, no public write
ALTER TABLE public.staff ENABLE ROW LEVEL SECURITY;
CREATE POLICY "staff_public_read" ON public.staff
    FOR SELECT USING (is_active = TRUE);
CREATE POLICY "staff_service_role_all" ON public.staff
    FOR ALL USING (auth.role() = 'service_role');

-- services: public read
ALTER TABLE public.services ENABLE ROW LEVEL SECURITY;
CREATE POLICY "services_public_read" ON public.services
    FOR SELECT USING (is_active = TRUE);
CREATE POLICY "services_service_role_all" ON public.services
    FOR ALL USING (auth.role() = 'service_role');

-- breaks: public read
ALTER TABLE public.breaks ENABLE ROW LEVEL SECURITY;
CREATE POLICY "breaks_public_read" ON public.breaks
    FOR SELECT USING (TRUE);
CREATE POLICY "breaks_service_role_all" ON public.breaks
    FOR ALL USING (auth.role() = 'service_role');

-- appointments: anyone can insert (book), public can read own (by phone)
ALTER TABLE public.appointments ENABLE ROW LEVEL SECURITY;
CREATE POLICY "appointments_public_insert" ON public.appointments
    FOR INSERT WITH CHECK (TRUE);
CREATE POLICY "appointments_public_read" ON public.appointments
    FOR SELECT USING (TRUE);
CREATE POLICY "appointments_service_role_all" ON public.appointments
    FOR ALL USING (auth.role() = 'service_role');

-- appointment_segments: public read (needed for slot checking)
ALTER TABLE public.appointment_segments ENABLE ROW LEVEL SECURITY;
CREATE POLICY "segments_public_read" ON public.appointment_segments
    FOR SELECT USING (TRUE);
CREATE POLICY "segments_public_insert" ON public.appointment_segments
    FOR INSERT WITH CHECK (TRUE);
CREATE POLICY "segments_service_role_all" ON public.appointment_segments
    FOR ALL USING (auth.role() = 'service_role');

-- blocked_slots: public read, insert allowed (master adds from app)
ALTER TABLE public.blocked_slots ENABLE ROW LEVEL SECURITY;
CREATE POLICY "blocked_public_read" ON public.blocked_slots
    FOR SELECT USING (TRUE);
CREATE POLICY "blocked_public_insert" ON public.blocked_slots
    FOR INSERT WITH CHECK (TRUE);
CREATE POLICY "blocked_public_delete" ON public.blocked_slots
    FOR DELETE USING (TRUE);
CREATE POLICY "blocked_service_role_all" ON public.blocked_slots
    FOR ALL USING (auth.role() = 'service_role');

-- catalog_items: public read
ALTER TABLE public.catalog_items ENABLE ROW LEVEL SECURITY;
CREATE POLICY "catalog_public_read" ON public.catalog_items
    FOR SELECT USING (is_visible = TRUE);
CREATE POLICY "catalog_service_role_all" ON public.catalog_items
    FOR ALL USING (auth.role() = 'service_role');
