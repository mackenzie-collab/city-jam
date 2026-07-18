-- Restrict matchmaking queue rows to their owning authenticated user.

drop policy if exists "match_queue_all" on public.match_queue;
drop policy if exists "match_queue_select_own" on public.match_queue;
drop policy if exists "match_queue_insert_own" on public.match_queue;
drop policy if exists "match_queue_update_own" on public.match_queue;
drop policy if exists "match_queue_delete_own" on public.match_queue;

create policy "match_queue_select_own"
  on public.match_queue
  for select
  to authenticated
  using (auth.uid()::text = user_id);

create policy "match_queue_insert_own"
  on public.match_queue
  for insert
  to authenticated
  with check (auth.uid()::text = user_id);

create policy "match_queue_update_own"
  on public.match_queue
  for update
  to authenticated
  using (auth.uid()::text = user_id)
  with check (auth.uid()::text = user_id);

create policy "match_queue_delete_own"
  on public.match_queue
  for delete
  to authenticated
  using (auth.uid()::text = user_id);
