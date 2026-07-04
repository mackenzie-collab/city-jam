-- Bind Blind Echo transmit/fade decisions to the signed-in session participant.

create index if not exists match_queue_session_user_idx
  on public.match_queue (session_id, user_id, status)
  where session_id is not null;

alter table public.session_decisions enable row level security;

drop policy if exists "session_decisions_all" on public.session_decisions;
drop policy if exists "session_decisions_select_participants" on public.session_decisions;
drop policy if exists "session_decisions_insert_own_participant" on public.session_decisions;
drop policy if exists "session_decisions_update_own_participant" on public.session_decisions;

revoke all on public.session_decisions from anon;
revoke delete on public.session_decisions from authenticated;
grant select, insert, update on public.session_decisions to authenticated;

create policy "session_decisions_select_participants"
  on public.session_decisions
  for select
  to authenticated
  using (
    exists (
      select 1
      from public.match_queue mq
      where mq.session_id = session_decisions.session_id
        and mq.user_id = auth.uid()::text
        and mq.status = 'matched'
    )
  );

create policy "session_decisions_insert_own_participant"
  on public.session_decisions
  for insert
  to authenticated
  with check (
    user_id = auth.uid()::text
    and exists (
      select 1
      from public.match_queue mq
      where mq.session_id = session_decisions.session_id
        and mq.user_id = auth.uid()::text
        and mq.status = 'matched'
    )
  );

create policy "session_decisions_update_own_participant"
  on public.session_decisions
  for update
  to authenticated
  using (
    user_id = auth.uid()::text
    and exists (
      select 1
      from public.match_queue mq
      where mq.session_id = session_decisions.session_id
        and mq.user_id = auth.uid()::text
        and mq.status = 'matched'
    )
  )
  with check (
    user_id = auth.uid()::text
    and exists (
      select 1
      from public.match_queue mq
      where mq.session_id = session_decisions.session_id
        and mq.user_id = auth.uid()::text
        and mq.status = 'matched'
    )
  );
