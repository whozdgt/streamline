-- Streamline: points, study pets and crates saved to your account, so they follow you to every device.
-- Run ONCE: Supabase Dashboard > SQL Editor > New query > paste all of this > Run.
-- Safe to run again. It runs as one transaction: if anything fails, nothing is changed.
--
-- One row per person: the app's whole points.json (balance, lifetime points, streak, badges, pets) as JSON.
-- Only you can read or change your own row. Deleting your account deletes it too.

begin;

create table if not exists public.study_progress (
  user_id    uuid primary key references auth.users(id) on delete cascade,
  data       jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);
alter table public.study_progress enable row level security;

-- keep a row small: points.json is a few KB; 256 KB is far more than it can ever need
alter table public.study_progress drop constraint if exists study_progress_size;
alter table public.study_progress add constraint study_progress_size check (pg_column_size(data) < 262144);

drop policy if exists "study_progress: read own" on public.study_progress;
create policy "study_progress: read own" on public.study_progress
  for select to authenticated using (user_id = auth.uid());
drop policy if exists "study_progress: add own" on public.study_progress;
create policy "study_progress: add own" on public.study_progress
  for insert to authenticated with check (user_id = auth.uid());
drop policy if exists "study_progress: change own" on public.study_progress;
create policy "study_progress: change own" on public.study_progress
  for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());

revoke all on public.study_progress from anon;
grant select, insert, update on public.study_progress to authenticated;

commit;
