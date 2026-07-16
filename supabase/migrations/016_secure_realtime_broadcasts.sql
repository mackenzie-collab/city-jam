-- Restrict private Realtime Broadcast channels used for live audio controls.
-- Client channels must set config.private = true for these policies to apply.

alter table realtime.messages enable row level security;

drop policy if exists "matched users can receive webrtc signals" on realtime.messages;
create policy "matched users can receive webrtc signals"
on realtime.messages
for select
to authenticated
using (
  realtime.messages.extension = 'broadcast'
  and (select realtime.topic()) like 'webrtc:%'
  and exists (
    select 1
    from public.match_queue mq
    where mq.status = 'matched'
      and mq.session_id::text = split_part((select realtime.topic()), ':', 2)
      and mq.user_id = (select auth.uid())::text
  )
);

drop policy if exists "matched users can send webrtc signals" on realtime.messages;
create policy "matched users can send webrtc signals"
on realtime.messages
for insert
to authenticated
with check (
  realtime.messages.extension = 'broadcast'
  and (select realtime.topic()) like 'webrtc:%'
  and exists (
    select 1
    from public.match_queue mq
    where mq.status = 'matched'
      and mq.session_id::text = split_part((select realtime.topic()), ':', 2)
      and mq.user_id = (select auth.uid())::text
  )
);

drop policy if exists "room listeners can receive host sync" on realtime.messages;
create policy "room listeners can receive host sync"
on realtime.messages
for select
to anon, authenticated
using (
  realtime.messages.extension = 'broadcast'
  and (select realtime.topic()) like 'room-sync:%'
  and exists (
    select 1
    from public.listening_rooms lr
    where lr.id::text = split_part((select realtime.topic()), ':', 2)
  )
);

drop policy if exists "room hosts can send host sync" on realtime.messages;
create policy "room hosts can send host sync"
on realtime.messages
for insert
to authenticated
with check (
  realtime.messages.extension = 'broadcast'
  and (select realtime.topic()) like 'room-sync:%'
  and exists (
    select 1
    from public.listening_rooms lr
    where lr.id::text = split_part((select realtime.topic()), ':', 2)
      and (lr.host_user_id = (select auth.uid())::text or lr.creator_id = (select auth.uid())::text)
  )
);
