-- Streamline: notes (and their photos) saved to your account, so they follow you to every device.
-- Run ONCE: Supabase Dashboard > SQL Editor > New query > paste all of this > Run.
-- Safe to run again. It runs as one transaction: if anything fails, nothing is changed.
--
-- Only you can read or change your notes and their photos. Deleting your account deletes them too.

begin;

create table if not exists public.notes (
  id       uuid primary key,
  user_id  uuid not null references auth.users(id) on delete cascade,
  title    text not null default '' check (char_length(title) <= 500),
  body     text not null default '' check (char_length(body) <= 200000),
  subject  text not null default '' check (char_length(subject) <= 100),
  photos   jsonb not null default '[]'::jsonb check (jsonb_typeof(photos) = 'array' and jsonb_array_length(photos) <= 50),
  created  double precision not null default 0,       -- the app's clock, in milliseconds
  updated  double precision not null default 0,       -- the newer copy wins when two devices edit
  deleted  boolean not null default false              -- kept so your other devices learn a note was deleted
);
create index if not exists notes_user on public.notes (user_id);
alter table public.notes enable row level security;

drop policy if exists "notes: read own" on public.notes;
create policy "notes: read own" on public.notes
  for select to authenticated using (user_id = auth.uid());
drop policy if exists "notes: add own" on public.notes;
create policy "notes: add own" on public.notes
  for insert to authenticated with check (user_id = auth.uid());
drop policy if exists "notes: change own" on public.notes;
create policy "notes: change own" on public.notes
  for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());

-- a note can only list photos with names the app gives them ("3f2a9c1e-m1x2y3z4.jpg"): each name becomes part of a
-- file's path on your devices. NOT VALID: for every change from now on, without refusing notes already saved.
alter table public.notes drop constraint if exists notes_photo_names;
alter table public.notes add constraint notes_photo_names check (
  not jsonb_path_exists(photos, 'strict $[*] ? (@.type() != "string" || !(@ like_regex "^[0-9a-f]{8}-[0-9a-z]{1,16}[.]jpg$"))')) not valid;

revoke all on public.notes from anon;
grant select, insert, update on public.notes to authenticated;

-- ============ PHOTOS ============
-- Private: a photo can only be fetched by its owner, signed in. Files live in <user-id>/<name>.jpg.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values
  ('note-photos', 'note-photos', false, 5242880, array['image/jpeg'])
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "note-photos read own" on storage.objects;
drop policy if exists "note-photos write own" on storage.objects;
drop policy if exists "note-photos update own" on storage.objects;
drop policy if exists "note-photos delete own" on storage.objects;
create policy "note-photos read own" on storage.objects for select to authenticated
  using (bucket_id = 'note-photos' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "note-photos write own" on storage.objects for insert to authenticated
  with check (bucket_id = 'note-photos' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "note-photos update own" on storage.objects for update to authenticated
  using (bucket_id = 'note-photos' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "note-photos delete own" on storage.objects for delete to authenticated
  using (bucket_id = 'note-photos' and (storage.foldername(name))[1] = auth.uid()::text);

commit;
