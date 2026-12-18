  create table if not exists public.bambino_workspace (
    user_id uuid primary key references auth.users (id) on delete cascade,
    state jsonb not null,
    updated_at timestamptz not null default now()
  );

  create or replace function public.touch_bambino_workspace_updated_at()
  returns trigger
  language plpgsql
  as $$
  begin
    new.updated_at = now();
    return new;
  end;
  $$;

  drop trigger if exists bambino_workspace_updated_at on public.bambino_workspace;
  create trigger bambino_workspace_updated_at
    before update on public.bambino_workspace
    for each row
    execute function public.touch_bambino_workspace_updated_at();

  alter table public.bambino_workspace enable row level security;
  grant select, insert, update on public.bambino_workspace to authenticated;

  drop policy if exists "Users can read their own workspace" on public.bambino_workspace;
  create policy "Users can read their own workspace"
    on public.bambino_workspace
    for select
    to authenticated
    using (auth.uid() = user_id);

  drop policy if exists "Users can create their own workspace" on public.bambino_workspace;
  create policy "Users can create their own workspace"
    on public.bambino_workspace
    for insert
    to authenticated
    with check (auth.uid() = user_id);

  drop policy if exists "Users can update their own workspace" on public.bambino_workspace;
  create policy "Users can update their own workspace"
    on public.bambino_workspace
    for update
    to authenticated
    using (auth.uid() = user_id)
    with check (auth.uid() = user_id);

  insert into storage.buckets (id, name, public, file_size_limit)
  values ('bambino-project-files', 'bambino-project-files', false, 10485760)
  on conflict (id) do update
    set public = false,
        file_size_limit = excluded.file_size_limit;

  drop policy if exists "Users can read their own project files" on storage.objects;
  create policy "Users can read their own project files"
    on storage.objects
    for select
    to authenticated
    using (
      bucket_id = 'bambino-project-files'
      and (storage.foldername(name))[1] = auth.uid()::text
    );

  drop policy if exists "Users can upload their own project files" on storage.objects;
  create policy "Users can upload their own project files"
    on storage.objects
    for insert
    to authenticated
    with check (
      bucket_id = 'bambino-project-files'
      and (storage.foldername(name))[1] = auth.uid()::text
    );

  drop policy if exists "Users can delete their own project files" on storage.objects;
  create policy "Users can delete their own project files"
    on storage.objects
    for delete
    to authenticated
    using (
      bucket_id = 'bambino-project-files'
      and (storage.foldername(name))[1] = auth.uid()::text
    );

  do $$
  begin
    if not exists (
      select 1
      from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = 'bambino_workspace'
    ) then
      alter publication supabase_realtime add table public.bambino_workspace;
    end if;
  end
  $$;
