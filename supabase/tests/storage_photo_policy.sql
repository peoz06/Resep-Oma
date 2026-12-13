-- Jalankan hanya di basis data lokal/tes setelah migrasi Storage.
begin;

create policy "test previous open upload"
on storage.objects for insert to anon
with check (bucket_id = 'avatars');

set local role anon;
do $$
declare
  firebase_token jsonb := '{
    "iss":"https://securetoken.google.com/resep-oma", "aud":"resep-oma",
    "sub":"res_oma_test_owner", "firebase":{"sign_in_provider":"password"}
  }';
  denied_token jsonb;
begin
  foreach denied_token in array array[
    '{}'::jsonb,
    firebase_token || '{"sub":"res_oma_test_other"}',
    firebase_token || '{"iss":"https://securetoken.google.com/other"}',
    firebase_token || '{"aud":"other"}',
    firebase_token || '{"firebase":{"sign_in_provider":"anonymous"}}'
  ] loop
    perform set_config('request.jwt.claims', denied_token::text, true);
    begin
      insert into storage.objects (bucket_id, name)
      values ('avatars', 'res_oma_test_owner/denied.jpg');
      raise exception 'Policy seharusnya menolak upload';
    exception when insufficient_privilege then null;
    end;
  end loop;

  perform set_config('request.jwt.claims', firebase_token::text, true);
  insert into storage.objects (bucket_id, name)
  values ('avatars', 'res_oma_test_owner/avatar.jpg'),
         ('recipe-images', 'res_oma_test_owner/recipe.webp');
end
$$;

reset role;
do $$
begin
  if (select count(*) from storage.buckets
      where id in ('avatars', 'recipe-images') and public and file_size_limit = 5242880
        and allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp']) != 2 then
    raise exception 'Kedua bucket harus memiliki batas foto yang sama';
  end if;
end
$$;

rollback;
