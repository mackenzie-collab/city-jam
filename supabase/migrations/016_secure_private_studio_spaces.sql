-- Secure private Studio collaboration, circles, and listening-room writes.

create schema if not exists private;

grant usage on schema private to authenticated;

create index if not exists music_projects_owner_idx
  on public.music_projects (owner_id);

create index if not exists collab_workspaces_owner_idx
  on public.collab_workspaces (owner_id);

create index if not exists collab_workspaces_project_idx
  on public.collab_workspaces (project_id);

create index if not exists collab_tasks_workspace_idx
  on public.collab_tasks (workspace_id);

create index if not exists circle_members_user_idx
  on public.circle_members (user_id);

create index if not exists listening_rooms_creator_idx
  on public.listening_rooms (creator_id);

create index if not exists listening_room_reactions_user_idx
  on public.listening_room_reactions (user_id);

create or replace function private.is_circle_member(p_circle_id uuid, p_user_id text)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select p_user_id is not null
    and exists (
      select 1
      from public.circle_members cm
      where cm.circle_id = p_circle_id
        and cm.user_id = p_user_id
    );
$$;

revoke all on function private.is_circle_member(uuid, text) from public;
grant execute on function private.is_circle_member(uuid, text) to authenticated;

create or replace function public.join_circle_by_invite(p_invite_code text)
returns public.circles
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user_id text := (select auth.uid())::text;
  v_circle public.circles%rowtype;
begin
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;

  select *
    into v_circle
  from public.circles
  where invite_code = upper(trim(p_invite_code));

  if not found then
    raise exception 'Invalid invite code' using errcode = 'P0002';
  end if;

  insert into public.circle_members (circle_id, user_id)
  values (v_circle.id, v_user_id)
  on conflict (circle_id, user_id) do nothing;

  return v_circle;
end;
$$;

revoke all on function public.join_circle_by_invite(text) from public;
grant execute on function public.join_circle_by_invite(text) to authenticated;

drop policy if exists "music_projects_all" on public.music_projects;
drop policy if exists "music_projects_select_own" on public.music_projects;
drop policy if exists "music_projects_insert_own" on public.music_projects;
drop policy if exists "music_projects_update_own" on public.music_projects;
drop policy if exists "music_projects_delete_own" on public.music_projects;

create policy "music_projects_select_own"
  on public.music_projects for select
  to authenticated
  using ((select auth.uid())::text = owner_id);

create policy "music_projects_insert_own"
  on public.music_projects for insert
  to authenticated
  with check ((select auth.uid())::text = owner_id);

create policy "music_projects_update_own"
  on public.music_projects for update
  to authenticated
  using ((select auth.uid())::text = owner_id)
  with check ((select auth.uid())::text = owner_id);

create policy "music_projects_delete_own"
  on public.music_projects for delete
  to authenticated
  using ((select auth.uid())::text = owner_id);

drop policy if exists "collab_workspaces_all" on public.collab_workspaces;
drop policy if exists "collab_workspaces_select_own" on public.collab_workspaces;
drop policy if exists "collab_workspaces_insert_own" on public.collab_workspaces;
drop policy if exists "collab_workspaces_update_own" on public.collab_workspaces;
drop policy if exists "collab_workspaces_delete_own" on public.collab_workspaces;

create policy "collab_workspaces_select_own"
  on public.collab_workspaces for select
  to authenticated
  using ((select auth.uid())::text = owner_id);

create policy "collab_workspaces_insert_own"
  on public.collab_workspaces for insert
  to authenticated
  with check (
    (select auth.uid())::text = owner_id
    and (
      project_id is null
      or exists (
        select 1
        from public.music_projects mp
        where mp.id = project_id
          and mp.owner_id = (select auth.uid())::text
      )
    )
  );

create policy "collab_workspaces_update_own"
  on public.collab_workspaces for update
  to authenticated
  using ((select auth.uid())::text = owner_id)
  with check (
    (select auth.uid())::text = owner_id
    and (
      project_id is null
      or exists (
        select 1
        from public.music_projects mp
        where mp.id = project_id
          and mp.owner_id = (select auth.uid())::text
      )
    )
  );

create policy "collab_workspaces_delete_own"
  on public.collab_workspaces for delete
  to authenticated
  using ((select auth.uid())::text = owner_id);

drop policy if exists "collab_tasks_all" on public.collab_tasks;
drop policy if exists "collab_tasks_select_workspace_owner" on public.collab_tasks;
drop policy if exists "collab_tasks_insert_workspace_owner" on public.collab_tasks;
drop policy if exists "collab_tasks_update_workspace_owner" on public.collab_tasks;
drop policy if exists "collab_tasks_delete_workspace_owner" on public.collab_tasks;

create policy "collab_tasks_select_workspace_owner"
  on public.collab_tasks for select
  to authenticated
  using (
    exists (
      select 1
      from public.collab_workspaces cw
      where cw.id = workspace_id
        and cw.owner_id = (select auth.uid())::text
    )
  );

create policy "collab_tasks_insert_workspace_owner"
  on public.collab_tasks for insert
  to authenticated
  with check (
    exists (
      select 1
      from public.collab_workspaces cw
      where cw.id = workspace_id
        and cw.owner_id = (select auth.uid())::text
    )
  );

create policy "collab_tasks_update_workspace_owner"
  on public.collab_tasks for update
  to authenticated
  using (
    exists (
      select 1
      from public.collab_workspaces cw
      where cw.id = workspace_id
        and cw.owner_id = (select auth.uid())::text
    )
  )
  with check (
    exists (
      select 1
      from public.collab_workspaces cw
      where cw.id = workspace_id
        and cw.owner_id = (select auth.uid())::text
    )
  );

create policy "collab_tasks_delete_workspace_owner"
  on public.collab_tasks for delete
  to authenticated
  using (
    exists (
      select 1
      from public.collab_workspaces cw
      where cw.id = workspace_id
        and cw.owner_id = (select auth.uid())::text
    )
  );

drop policy if exists "circles_all" on public.circles;
drop policy if exists "circles_select_member" on public.circles;
drop policy if exists "circles_insert_own" on public.circles;
drop policy if exists "circles_update_owner" on public.circles;
drop policy if exists "circles_delete_owner" on public.circles;

create policy "circles_select_member"
  on public.circles for select
  to authenticated
  using (
    owner_id = (select auth.uid())::text
    or private.is_circle_member(id, (select auth.uid())::text)
  );

create policy "circles_insert_own"
  on public.circles for insert
  to authenticated
  with check (owner_id = (select auth.uid())::text);

create policy "circles_update_owner"
  on public.circles for update
  to authenticated
  using (owner_id = (select auth.uid())::text)
  with check (owner_id = (select auth.uid())::text);

create policy "circles_delete_owner"
  on public.circles for delete
  to authenticated
  using (owner_id = (select auth.uid())::text);

drop policy if exists "circle_members_all" on public.circle_members;
drop policy if exists "circle_members_select_circle_members" on public.circle_members;
drop policy if exists "circle_members_insert_owner_self" on public.circle_members;
drop policy if exists "circle_members_delete_self" on public.circle_members;

create policy "circle_members_select_circle_members"
  on public.circle_members for select
  to authenticated
  using (private.is_circle_member(circle_id, (select auth.uid())::text));

create policy "circle_members_insert_owner_self"
  on public.circle_members for insert
  to authenticated
  with check (
    user_id = (select auth.uid())::text
    and exists (
      select 1
      from public.circles c
      where c.id = circle_id
        and c.owner_id = (select auth.uid())::text
    )
  );

create policy "circle_members_delete_self"
  on public.circle_members for delete
  to authenticated
  using (user_id = (select auth.uid())::text);

drop policy if exists "circle_posts_all" on public.circle_posts;
drop policy if exists "circle_posts_select_member" on public.circle_posts;
drop policy if exists "circle_posts_insert_member_self" on public.circle_posts;
drop policy if exists "circle_posts_update_author" on public.circle_posts;
drop policy if exists "circle_posts_delete_author" on public.circle_posts;

create policy "circle_posts_select_member"
  on public.circle_posts for select
  to authenticated
  using (private.is_circle_member(circle_id, (select auth.uid())::text));

create policy "circle_posts_insert_member_self"
  on public.circle_posts for insert
  to authenticated
  with check (
    author_id = (select auth.uid())::text
    and private.is_circle_member(circle_id, (select auth.uid())::text)
  );

create policy "circle_posts_update_author"
  on public.circle_posts for update
  to authenticated
  using (author_id = (select auth.uid())::text)
  with check (
    author_id = (select auth.uid())::text
    and private.is_circle_member(circle_id, (select auth.uid())::text)
  );

create policy "circle_posts_delete_author"
  on public.circle_posts for delete
  to authenticated
  using (author_id = (select auth.uid())::text);

drop policy if exists "listening_rooms_all" on public.listening_rooms;
drop policy if exists "listening_rooms_select_public" on public.listening_rooms;
drop policy if exists "listening_rooms_insert_host" on public.listening_rooms;
drop policy if exists "listening_rooms_update_host" on public.listening_rooms;
drop policy if exists "listening_rooms_delete_host" on public.listening_rooms;

create policy "listening_rooms_select_public"
  on public.listening_rooms for select
  to anon, authenticated
  using (true);

create policy "listening_rooms_insert_host"
  on public.listening_rooms for insert
  to authenticated
  with check (
    creator_id = (select auth.uid())::text
    and coalesce(nullif(host_user_id, ''), creator_id) = (select auth.uid())::text
  );

create policy "listening_rooms_update_host"
  on public.listening_rooms for update
  to authenticated
  using (
    creator_id = (select auth.uid())::text
    or host_user_id = (select auth.uid())::text
  )
  with check (
    creator_id = (select auth.uid())::text
    and coalesce(nullif(host_user_id, ''), creator_id) = (select auth.uid())::text
  );

create policy "listening_rooms_delete_host"
  on public.listening_rooms for delete
  to authenticated
  using (
    creator_id = (select auth.uid())::text
    or host_user_id = (select auth.uid())::text
  );

drop policy if exists "listening_reactions_all" on public.listening_room_reactions;
drop policy if exists "listening_reactions_select_public" on public.listening_room_reactions;
drop policy if exists "listening_reactions_insert_self" on public.listening_room_reactions;
drop policy if exists "listening_reactions_update_self" on public.listening_room_reactions;
drop policy if exists "listening_reactions_delete_self" on public.listening_room_reactions;

create policy "listening_reactions_select_public"
  on public.listening_room_reactions for select
  to anon, authenticated
  using (true);

create policy "listening_reactions_insert_self"
  on public.listening_room_reactions for insert
  to authenticated
  with check (user_id = (select auth.uid())::text);

create policy "listening_reactions_update_self"
  on public.listening_room_reactions for update
  to authenticated
  using (user_id = (select auth.uid())::text)
  with check (user_id = (select auth.uid())::text);

create policy "listening_reactions_delete_self"
  on public.listening_room_reactions for delete
  to authenticated
  using (user_id = (select auth.uid())::text);
