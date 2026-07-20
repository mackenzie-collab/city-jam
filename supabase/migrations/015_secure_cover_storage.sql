-- Restrict profile cover writes to the authenticated owner path.
-- Cover images are public to read, but only the owner may create, replace,
-- or delete objects under their own user-id prefix.

drop policy if exists "covers_public_insert" on storage.objects;
drop policy if exists "covers_public_update" on storage.objects;
drop policy if exists "covers_public_delete" on storage.objects;

do $$ begin
  create policy "covers_owner_insert" on storage.objects
    for insert
    to authenticated
    with check (
      bucket_id = 'covers'
      and auth.uid()::text = (storage.foldername(name))[1]
    );
exception when duplicate_object then null; end $$;

do $$ begin
  create policy "covers_owner_update" on storage.objects
    for update
    to authenticated
    using (
      bucket_id = 'covers'
      and auth.uid()::text = (storage.foldername(name))[1]
    )
    with check (
      bucket_id = 'covers'
      and auth.uid()::text = (storage.foldername(name))[1]
    );
exception when duplicate_object then null; end $$;

do $$ begin
  create policy "covers_owner_delete" on storage.objects
    for delete
    to authenticated
    using (
      bucket_id = 'covers'
      and auth.uid()::text = (storage.foldername(name))[1]
    );
exception when duplicate_object then null; end $$;
