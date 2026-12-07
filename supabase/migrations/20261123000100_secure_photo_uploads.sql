insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
  ('avatars', 'avatars', true, 5242880, array['image/jpeg', 'image/png', 'image/webp']),
  ('recipe-images', 'recipe-images', true, 5242880, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update
set public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

-- Restrictive supaya policy anon lama tidak dapat memberikan akses kembali.
create policy "Resep Oma: verify Firebase photo owner"
on storage.objects as restrictive for insert to public
with check (
  bucket_id not in ('avatars', 'recipe-images')
  or (
    (select auth.jwt()->>'iss') = 'https://securetoken.google.com/resep-oma'
    and (select auth.jwt()->>'aud') = 'resep-oma'
    and (select auth.jwt()->'firebase'->>'sign_in_provider') in ('password', 'google.com')
    and cardinality(storage.foldername(name)) = 1
    and (storage.foldername(name))[1] = (select nullif(auth.jwt()->>'sub', ''))
  )
);

-- Firebase JWT tanpa custom claim role memakai peran DB anon, tetapi tetap wajib lolos policy di atas.
create policy "Resep Oma: allow photo inserts"
on storage.objects for insert to anon, authenticated
with check (bucket_id in ('avatars', 'recipe-images'));

create policy "Resep Oma: no client photo updates"
on storage.objects as restrictive for update to public
using (bucket_id not in ('avatars', 'recipe-images'))
with check (bucket_id not in ('avatars', 'recipe-images'));

create policy "Resep Oma: no client photo deletes"
on storage.objects as restrictive for delete to public
using (bucket_id not in ('avatars', 'recipe-images'));
