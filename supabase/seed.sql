-- ============================================================
-- Seed Data - Kuaför Sistemi
-- ============================================================

-- Staff
INSERT INTO public.staff (id, name, role, phone, working_start, working_end) VALUES
    ('a1b2c3d4-0000-0000-0000-000000000001', 'Ahmet Usta', 'master', '05551234567', '09:00', '20:00'),
    ('a1b2c3d4-0000-0000-0000-000000000002', 'Mehmet Çırak', 'apprentice', '05559876543', '09:00', '20:00');

-- Breaks (öğle molası her gün 13:00-13:30)
INSERT INTO public.breaks (staff_id, day_of_week, start_time, end_time, label) VALUES
    ('a1b2c3d4-0000-0000-0000-000000000001', 1, '13:00', '13:30', 'Öğle Molası'),
    ('a1b2c3d4-0000-0000-0000-000000000001', 2, '13:00', '13:30', 'Öğle Molası'),
    ('a1b2c3d4-0000-0000-0000-000000000001', 3, '13:00', '13:30', 'Öğle Molası'),
    ('a1b2c3d4-0000-0000-0000-000000000001', 4, '13:00', '13:30', 'Öğle Molası'),
    ('a1b2c3d4-0000-0000-0000-000000000001', 5, '13:00', '13:30', 'Öğle Molası'),
    ('a1b2c3d4-0000-0000-0000-000000000001', 6, '13:00', '13:30', 'Öğle Molası'),
    ('a1b2c3d4-0000-0000-0000-000000000002', 1, '13:00', '13:30', 'Öğle Molası'),
    ('a1b2c3d4-0000-0000-0000-000000000002', 2, '13:00', '13:30', 'Öğle Molası'),
    ('a1b2c3d4-0000-0000-0000-000000000002', 3, '13:00', '13:30', 'Öğle Molası'),
    ('a1b2c3d4-0000-0000-0000-000000000002', 4, '13:00', '13:30', 'Öğle Molası'),
    ('a1b2c3d4-0000-0000-0000-000000000002', 5, '13:00', '13:30', 'Öğle Molası'),
    ('a1b2c3d4-0000-0000-0000-000000000002', 6, '13:00', '13:30', 'Öğle Molası');

-- Services
INSERT INTO public.services (name, description, price, duration_minutes, assigned_role, apprentice_duration_minutes, display_order) VALUES
    -- Master only
    ('Saç Kesimi', 'Klasik ve modern saç kesimi', 150.00, 30, 'master', NULL, 1),
    ('Sakal Tasarımı', 'Sakal şekillendirme ve düzeltme', 100.00, 20, 'master', NULL, 2),
    ('Saç Boyama', 'Profesyonel saç boyama', 350.00, 60, 'master', NULL, 3),
    ('Saç + Sakal Kombo', 'Saç kesimi ve sakal tasarımı', 220.00, 50, 'master', NULL, 4),
    -- Apprentice only
    ('Saç Yıkama', 'Şampuan ve bakım', 50.00, 15, 'apprentice', NULL, 5),
    ('Fön', 'Saç kurutma ve şekillendirme', 75.00, 20, 'apprentice', NULL, 6),
    ('Cilt Maskesi', 'Yüz bakımı ve maske', 80.00, 25, 'apprentice', NULL, 7),
    ('Ağda', 'Yüz ağdası', 60.00, 15, 'apprentice', NULL, 8),
    -- Both (combined)
    ('Yıkama + Saç Kesimi', 'Önce yıkama (çırak), sonra kesim (usta)', 180.00, 45, 'both', 15, 9),
    ('Komple Bakım', 'Yıkama + Kesim + Sakal (çırak 15dk, usta 50dk)', 280.00, 65, 'both', 15, 10);

-- Catalog Items (sample)
INSERT INTO public.catalog_items (category, title, description, price, display_order) VALUES
    ('classic', 'Klasik Kesim', 'Zamansız klasik erkek kesimi', 150.00, 1),
    ('classic', 'Düzgün Yan', 'Düzgün yanlar, temiz üst', 150.00, 2),
    ('fade', 'Low Fade', 'Alçak geçiş fade kesimi', 180.00, 1),
    ('fade', 'Mid Fade', 'Orta geçiş fade kesimi', 180.00, 2),
    ('fade', 'High Fade', 'Yüksek geçiş fade kesimi', 200.00, 3),
    ('fade', 'Skin Fade', 'Deri görünen geçiş', 220.00, 4),
    ('beard', 'Kısa Sakal', 'Düzgün kısa sakal bakımı', 100.00, 1),
    ('beard', 'Uzun Sakal', 'Şekilli uzun sakal', 120.00, 2),
    ('beard', 'Çerçeve Sakal', 'Yüze göre çerçeve sakal', 130.00, 3),
    ('special', 'Deri Geçiş + Desen', 'Deri geçişli özel desen', 250.00, 1),
    ('special', 'Renkli Işıklar', 'Saç boyama özel model', 400.00, 2),
    ('product', 'Wax (Güçlü Tutuş)', 'Sertlik: 8/10 — 100ml', 85.00, 1),
    ('product', 'Matte Kil', 'Mat görünüm — 100ml', 90.00, 2),
    ('product', 'Saç Serumu', 'Nem ve parlaklık — 50ml', 70.00, 3),
    ('product', 'Sakal Yağı', 'Yumuşatıcı sakal yağı — 30ml', 75.00, 4),
    ('product', 'Şampuan (Erkek)', 'Günlük kullanım — 250ml', 60.00, 5);
