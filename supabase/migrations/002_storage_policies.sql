-- ============================================================
-- Supabase Storage - Catalog Images Bucket
-- ============================================================

-- Create the bucket (run in Supabase dashboard or via API)
-- INSERT INTO storage.buckets (id, name, public)
-- VALUES ('catalog-images', 'catalog-images', true);

-- Storage RLS Policies for catalog-images bucket
CREATE POLICY "catalog_images_public_read"
    ON storage.objects FOR SELECT
    USING (bucket_id = 'catalog-images');

CREATE POLICY "catalog_images_service_role_write"
    ON storage.objects FOR INSERT
    WITH CHECK (
        bucket_id = 'catalog-images'
        AND auth.role() = 'service_role'
    );

CREATE POLICY "catalog_images_service_role_update"
    ON storage.objects FOR UPDATE
    USING (
        bucket_id = 'catalog-images'
        AND auth.role() = 'service_role'
    );

CREATE POLICY "catalog_images_service_role_delete"
    ON storage.objects FOR DELETE
    USING (
        bucket_id = 'catalog-images'
        AND auth.role() = 'service_role'
    );

-- Avatar bucket for staff photos
CREATE POLICY "avatars_public_read"
    ON storage.objects FOR SELECT
    USING (bucket_id = 'avatars');

CREATE POLICY "avatars_service_role_write"
    ON storage.objects FOR INSERT
    WITH CHECK (
        bucket_id = 'avatars'
        AND auth.role() = 'service_role'
    );
