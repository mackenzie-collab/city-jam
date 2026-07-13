-- Secure public community and map-presence writes.
-- Reads stay public for the feed/map UI, but clients may only mutate their own rows.

alter table public.community_posts enable row level security;
alter table public.map_presence enable row level security;

drop policy if exists "community_posts_all" on public.community_posts;
drop policy if exists "community_posts_read_all" on public.community_posts;
drop policy if exists "community_posts_insert_own" on public.community_posts;
drop policy if exists "community_posts_update_own" on public.community_posts;
drop policy if exists "community_posts_delete_own" on public.community_posts;

create policy "community_posts_read_all"
  on public.community_posts for select
  using (true);

create policy "community_posts_insert_own"
  on public.community_posts for insert
  to authenticated
  with check (auth.uid()::text = user_id);

create policy "community_posts_update_own"
  on public.community_posts for update
  to authenticated
  using (auth.uid()::text = user_id)
  with check (auth.uid()::text = user_id);

create policy "community_posts_delete_own"
  on public.community_posts for delete
  to authenticated
  using (auth.uid()::text = user_id);

drop policy if exists "map_presence_all" on public.map_presence;
drop policy if exists "map_presence_read_all" on public.map_presence;
drop policy if exists "map_presence_insert_own" on public.map_presence;
drop policy if exists "map_presence_update_own" on public.map_presence;
drop policy if exists "map_presence_delete_own" on public.map_presence;

create policy "map_presence_read_all"
  on public.map_presence for select
  using (true);

create policy "map_presence_insert_own"
  on public.map_presence for insert
  to authenticated
  with check (auth.uid()::text = user_id);

create policy "map_presence_update_own"
  on public.map_presence for update
  to authenticated
  using (auth.uid()::text = user_id)
  with check (auth.uid()::text = user_id);

create policy "map_presence_delete_own"
  on public.map_presence for delete
  to authenticated
  using (auth.uid()::text = user_id);
