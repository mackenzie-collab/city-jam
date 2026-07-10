-- Secure Project Match listings and applications.
-- Listings stay publicly readable, but ownership and applicant messages are private.

drop policy if exists "project_needs_all" on public.project_needs;
drop policy if exists "project_applications_all" on public.project_applications;

create policy "project_needs_select_all"
  on public.project_needs for select
  using (true);

create policy "project_needs_insert_own"
  on public.project_needs for insert
  with check (author_id = auth.uid()::text);

create policy "project_needs_update_own"
  on public.project_needs for update
  using (author_id = auth.uid()::text)
  with check (author_id = auth.uid()::text);

create policy "project_needs_delete_own"
  on public.project_needs for delete
  using (author_id = auth.uid()::text);

create policy "project_applications_select_participants"
  on public.project_applications for select
  using (
    applicant_id = auth.uid()::text
    or exists (
      select 1
      from public.project_needs pn
      where pn.id = project_applications.need_id
        and pn.author_id = auth.uid()::text
    )
  );

create policy "project_applications_insert_own_pending"
  on public.project_applications for insert
  with check (
    applicant_id = auth.uid()::text
    and status = 'pending'
    and exists (
      select 1
      from public.project_needs pn
      where pn.id = project_applications.need_id
        and pn.status = 'open'
        and pn.author_id <> auth.uid()::text
    )
  );

create policy "project_applications_update_by_need_owner"
  on public.project_applications for update
  using (
    exists (
      select 1
      from public.project_needs pn
      where pn.id = project_applications.need_id
        and pn.author_id = auth.uid()::text
    )
  )
  with check (
    exists (
      select 1
      from public.project_needs pn
      where pn.id = project_applications.need_id
        and pn.author_id = auth.uid()::text
    )
  );

create policy "project_applications_update_own_pending"
  on public.project_applications for update
  using (
    applicant_id = auth.uid()::text
    and status = 'pending'
  )
  with check (
    applicant_id = auth.uid()::text
    and status = 'pending'
  );

create policy "project_applications_delete_participants"
  on public.project_applications for delete
  using (
    applicant_id = auth.uid()::text
    or exists (
      select 1
      from public.project_needs pn
      where pn.id = project_applications.need_id
        and pn.author_id = auth.uid()::text
    )
  );
