-- Streamline: third round of database fixes, from the security review of 2026-12-22.
-- Run ONCE: Supabase Dashboard > SQL Editor > New query > paste all of this > Run.
-- Safe to run again. It runs as one transaction: if anything fails, nothing is changed.
-- Needs all the other files in this folder to have been run already. It deletes nothing of anyone's.
-- When it's done it shows a small table: every line should start with "OK", or say what to look at.

begin;

-- ============ 1. A LIMIT ON HOW MUCH ONE ACCOUNT CAN KEEP ============
-- Signing up needs no email, and one account could fill the whole database, which would stop saving for everyone.
-- Real use stays far below all of these (10 MB of notes is around ten million letters). Sizes are what's really stored (Postgres squeezes long text). An account at
-- its limit can still read, shorten and delete.
-- (Each check runs once per request, after it, and undoes the request if it went over. The lock makes two requests
-- from the same account take turns, so sending many at once doesn't get past it.)
create or replace function public.notes_cap() returns trigger
language plpgsql security definer set search_path = '' as $$
declare u uuid; n bigint; b bigint;
begin
  for u in select distinct user_id from changed loop
    perform pg_advisory_xact_lock(hashtextextended(u::text, 1));
    select count(*), coalesce(sum(pg_column_size(t.title) + pg_column_size(t.body) + pg_column_size(t.photos)), 0)
      into n, b from public.notes t where t.user_id = u;
    if (tg_op = 'INSERT' and n > 10000) or b > 10 * 1024 * 1024 then
      if tg_op = 'UPDATE' then      -- making a note shorter is always allowed
        if (select coalesce(sum(pg_column_size(c.title) + pg_column_size(c.body) + pg_column_size(c.photos)), 0) from changed c where c.user_id = u)
           <= (select coalesce(sum(pg_column_size(c.title) + pg_column_size(c.body) + pg_column_size(c.photos)), 0) from before c where c.user_id = u) then
          continue;
        end if;
      end if;
      raise exception 'This account has reached its limit for notes' using errcode = 'check_violation';
    end if;
  end loop;
  return null;
end $$;
drop trigger if exists notes_cap_add on public.notes;
create trigger notes_cap_add after insert on public.notes
  referencing new table as changed for each statement execute function public.notes_cap();
drop trigger if exists notes_cap_change on public.notes;
create trigger notes_cap_change after update on public.notes
  referencing old table as before new table as changed for each statement execute function public.notes_cap();

-- to-dos (and whatever else is kept in dayline_items; each one already has a size limit from hardening.sql)
create or replace function public.dayline_items_cap() returns trigger
language plpgsql security definer set search_path = '' as $$
declare u uuid; n bigint; b bigint;
begin
  for u in select distinct user_id from changed loop
    perform pg_advisory_xact_lock(hashtextextended(u::text, 2));
    select count(*), coalesce(sum(pg_column_size(t.data)), 0) into n, b from public.dayline_items t where t.user_id = u;
    if (tg_op = 'INSERT' and n > 30000) or b > 15 * 1024 * 1024 then
      if tg_op = 'UPDATE' then
        if (select coalesce(sum(pg_column_size(c.data)), 0) from changed c where c.user_id = u)
           <= (select coalesce(sum(pg_column_size(c.data)), 0) from before c where c.user_id = u) then
          continue;
        end if;
      end if;
      raise exception 'This account has reached its limit for to-dos' using errcode = 'check_violation';
    end if;
  end loop;
  return null;
end $$;
drop trigger if exists dayline_items_cap_add on public.dayline_items;
create trigger dayline_items_cap_add after insert on public.dayline_items
  referencing new table as changed for each statement execute function public.dayline_items_cap();
drop trigger if exists dayline_items_cap_change on public.dayline_items;
create trigger dayline_items_cap_change after update on public.dayline_items
  referencing old table as before new table as changed for each statement execute function public.dayline_items_cap();

create or replace function public.playlists_cap() returns trigger
language plpgsql security definer set search_path = '' as $$
declare u uuid; n bigint; b bigint;
begin
  for u in select distinct owner from changed loop
    perform pg_advisory_xact_lock(hashtextextended(u::text, 3));
    select count(*), coalesce(sum(pg_column_size(t)), 0) into n, b from public.playlists t where t.owner = u;
    if n > 1000 or b > 1024 * 1024 then
      raise exception 'This account has reached its limit for playlists' using errcode = 'check_violation';
    end if;
  end loop;
  return null;
end $$;
drop trigger if exists playlists_cap_add on public.playlists;
create trigger playlists_cap_add after insert on public.playlists
  referencing new table as changed for each statement execute function public.playlists_cap();
drop trigger if exists playlists_cap_change on public.playlists;
create trigger playlists_cap_change after update on public.playlists
  referencing new table as changed for each statement execute function public.playlists_cap();

create or replace function public.playlist_tracks_cap() returns trigger
language plpgsql security definer set search_path = '' as $$
declare u uuid; n bigint; b bigint;
begin
  for u in select distinct p.owner from changed c join public.playlists p on p.id = c.playlist_id loop
    perform pg_advisory_xact_lock(hashtextextended(u::text, 4));
    select count(*), coalesce(sum(pg_column_size(t)), 0) into n, b
      from public.playlist_tracks t join public.playlists p on p.id = t.playlist_id where p.owner = u;
    if n > 60000 or b > 15 * 1024 * 1024 then
      raise exception 'This account has reached its limit for songs in playlists' using errcode = 'check_violation';
    end if;
  end loop;
  return null;
end $$;
drop trigger if exists playlist_tracks_cap_add on public.playlist_tracks;
create trigger playlist_tracks_cap_add after insert on public.playlist_tracks
  referencing new table as changed for each statement execute function public.playlist_tracks_cap();
drop trigger if exists playlist_tracks_cap_change on public.playlist_tracks;
create trigger playlist_tracks_cap_change after update on public.playlist_tracks
  referencing new table as changed for each statement execute function public.playlist_tracks_cap();

-- reports: 20 a day each. The time is always the database's own, so an older date can't be sent to get round it.
create or replace function public.reports_cap() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform pg_advisory_xact_lock(hashtextextended(new.reporter::text, 5));
  new.created_at := now();
  if (select count(*) from public.reports where reporter = new.reporter and created_at > now() - interval '1 day') >= 20 then
    raise exception 'Too many reports today' using errcode = 'check_violation';
  end if;
  return new;
end $$;
drop trigger if exists reports_cap on public.reports;
create trigger reports_cap before insert on public.reports for each row execute function public.reports_cap();

revoke all on function public.notes_cap(), public.dayline_items_cap(), public.playlists_cap(), public.playlist_tracks_cap(),
                       public.reports_cap() from public, anon, authenticated;

-- ============ 2. FILES: A LIMIT, AND ONLY THE APP'S OWN NAMES FOR NOTE PHOTOS ============
-- This rule is added on top of the ones already there (that's what "restrictive" means): it can only turn files away.
create or replace function public.may_add_file(bucket text, file text) returns boolean
language sql stable security definer set search_path = '' as $$
  select case when bucket not in ('avatars', 'banners', 'artist-photos', 'note-photos') then true else
    auth.uid() is not null
    and file !~ '(^|/)[.][.]?(/|$)'
    and (bucket <> 'note-photos' or file ~ ('^' || auth.uid()::text || '/[0-9a-f]{8}-[0-9a-z]{1,16}[.]jpg$'))
    and (select count(*) from storage.objects o where o.bucket_id = bucket and o.name like auth.uid()::text || '/%')
        < case when bucket in ('avatars', 'banners') then 30 else 1000 end
    and (select coalesce(sum((o.metadata ->> 'size')::bigint), 0) from storage.objects o
         where o.bucket_id in ('avatars', 'banners', 'artist-photos', 'note-photos') and o.name like auth.uid()::text || '/%')
        < 200 * 1024 * 1024
  end;
$$;
revoke all on function public.may_add_file(text, text) from public, anon;
grant execute on function public.may_add_file(text, text) to authenticated;
drop policy if exists "streamline file limits" on storage.objects;
create policy "streamline file limits" on storage.objects as restrictive for insert to authenticated
  with check (public.may_add_file(bucket_id, name));

-- a note can only list photos with names the app gives them ("3f2a9c1e-m1x2y3z4.jpg"): each name becomes part of a
-- file's path on your devices. NOT VALID: for every change from now on, without refusing notes already saved.
alter table public.notes drop constraint if exists notes_photo_names;
alter table public.notes add constraint notes_photo_names check (
  not jsonb_path_exists(photos, 'strict $[*] ? (@.type() != "string" || !(@ like_regex "^[0-9a-f]{8}-[0-9a-z]{1,16}[.]jpg$"))')) not valid;

-- profile pictures and banners: the strict rules from hardening.sql again, in case images.sql was run after it
alter table public.profiles drop constraint if exists avatar_in_own_folder;
alter table public.profiles add constraint avatar_in_own_folder check (
  avatar_path is null or avatar_path ~ ('^' || id::text || '/avatar-[0-9]+\.(jpg|jpeg|png|webp)$')) not valid;
alter table public.profiles drop constraint if exists banner_in_own_folder;
alter table public.profiles add constraint banner_in_own_folder check (
  banner_path is null or banner_path ~ ('^' || id::text || '/banner-[0-9]+\.(jpg|jpeg|png|webp|gif)$')) not valid;

-- ============ 3. RECOVERY CODES: ONE PERSON CAN'T LOCK EVERYONE ELSE OUT ============
-- Sixty wrong tries a minute from anyone made recovery "busy" for everybody, and five an hour locked one username for
-- its real owner too. Tries are now counted by where they come from: ten a minute from one internet address, and five
-- an hour for one username from one address. Two much higher limits stay for everyone together. (A code has 80 random
-- bits, so even those allow nowhere near enough tries to guess one.)
-- The address itself isn't kept, only a scrambled form of it, for about a day.
create table if not exists public.recovery_salt (
  one  boolean primary key default true check (one),
  salt text not null default encode(extensions.gen_random_bytes(16), 'hex')
);
alter table public.recovery_salt enable row level security;
revoke all on public.recovery_salt from anon, authenticated;
insert into public.recovery_salt default values on conflict do nothing;

alter table public.recovery_attempts add column if not exists source text not null default '';
create index if not exists recovery_attempts_source_idx on public.recovery_attempts (source, at);

create or replace function public.recovery_source() returns text
language plpgsql stable security definer set search_path = '' as $$
declare h jsonb; a text;
begin
  begin h := nullif(current_setting('request.headers', true), '')::jsonb; exception when others then h := null; end;
  -- Cloudflare, in front of Supabase, sets the first one itself; the second can be made up by the sender
  a := coalesce(nullif(trim(h ->> 'cf-connecting-ip'), ''), nullif(trim(split_part(h ->> 'x-forwarded-for', ',', 1)), ''), 'unknown');
  return left(encode(extensions.digest((select salt from public.recovery_salt) || a, 'sha256'), 'hex'), 24);
end $$;
revoke all on function public.recovery_source() from public, anon, authenticated;

create or replace function public.reset_password_with_code_(uname text, code text, new_password text) returns text
language plpgsql volatile security definer set search_path = '' as $$
declare
  -- only the start of what was sent is looked at, so a huge "username" or "code" costs nothing to turn down
  u text := lower(trim(left(coalesce(uname, ''), 64)));
  c text := upper(regexp_replace(left(coalesce(code, ''), 64), '[^A-Za-z0-9]', '', 'g'));
  src text := public.recovery_source();
  uid uuid;
  h text;
  right_code boolean;
begin
  if new_password is null or char_length(new_password) < 8 or octet_length(new_password) > 72 then return 'weak'; end if;
  -- No account can have a name outside the app's rule (hardening-2.sql), and noting each try under whatever name was
  -- sent would let one person fill the table with junk names.
  if u !~ '^[a-z0-9_]{3,20}$' then return 'wrong'; end if;
  delete from public.recovery_attempts where at < now() - interval '1 day';
  if (select count(*) from public.recovery_attempts where source = src and at > now() - interval '1 minute') >= 10
     or (select count(*) from public.recovery_attempts where at > now() - interval '1 minute') >= 600 then return 'busy'; end if;
  if (select count(*) from public.recovery_attempts where username = u and source = src and at > now() - interval '1 hour') >= 5
     or (select count(*) from public.recovery_attempts where username = u and at > now() - interval '1 hour') >= 100 then return 'too_many'; end if;

  select id into uid from auth.users where email = u || '@users.invalid';
  if uid is not null then select code_hash into h from public.recovery_codes where user_id = uid; end if;
  if h is null then
    perform extensions.crypt(c, extensions.gen_salt('bf', 8));      -- take as long as a real check
    insert into public.recovery_attempts (username, source) values (u, src);
    return 'wrong';
  end if;
  -- the code is always checked, even when it's the wrong length, so a real account's answer takes as long as anyone's
  right_code := extensions.crypt(c, h) = h;
  if char_length(c) <> 16 or not right_code then
    insert into public.recovery_attempts (username, source) values (u, src);
    return 'wrong';
  end if;

  update auth.users set encrypted_password = extensions.crypt(new_password, extensions.gen_salt('bf', 10)), updated_at = now()
    where id = uid;
  -- signed out everywhere: whoever had the old password loses their way in
  delete from auth.sessions where user_id = uid;
  delete from auth.refresh_tokens where user_id = uid::text;
  delete from public.recovery_codes where user_id = uid;
  delete from public.recovery_attempts where username = u;
  return 'ok';
end $$;
revoke all on function public.reset_password_with_code_(text, text, text) from public, anon, authenticated;

commit;

-- make the API notice the changes straight away
notify pgrst, 'reload schema';

-- ============ HOW IT WENT ============
-- Counts and sizes only: no names, and nothing anyone wrote.
select * from (
  select 1 as line, case when count(*) = 9 then 'OK' else 'LOOK' end as result,
         'Limits per account in place: ' || count(*) || ' of 9' as what
    from pg_trigger where not tgisinternal and tgname in ('notes_cap_add', 'notes_cap_change', 'dayline_items_cap_add', 'dayline_items_cap_change',
         'playlists_cap_add', 'playlists_cap_change', 'playlist_tracks_cap_add', 'playlist_tracks_cap_change', 'reports_cap')
  union all
  select 2, case when exists (select 1 from pg_policy where polname = 'streamline file limits' and not polpermissive)
                  and exists (select 1 from pg_roles where rolname = current_user and (rolbypassrls or rolsuper)) then 'OK' else 'LOOK' end,
         'Limit on files in place'
  union all
  select 3, case when count(*) = 3 then 'OK' else 'LOOK' end, 'Picture and photo name rules in place: ' || count(*) || ' of 3'
    from pg_constraint where conname in ('notes_photo_names', 'avatar_in_own_folder', 'banner_in_own_folder')
  union all
  select 4, case when count(*) = 0 then 'OK' else 'LOOK' end,
         'Tables without row security: ' || coalesce(string_agg(c.relname, ', ' order by c.relname), 'none')
    from pg_class c where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p') and not c.relrowsecurity
  union all
  select 5, case when count(*) = 0 then 'OK' else 'LOOK' end, 'Notes with a photo name the app wouldn''t give: ' || count(*)
    from public.notes where jsonb_path_exists(photos, 'strict $[*] ? (@.type() != "string" || !(@ like_regex "^[0-9a-f]{8}-[0-9a-z]{1,16}[.]jpg$"))')
  union all
  select 6, case when count(*) = 0 then 'OK' else 'LOOK' end,
         'Folders left by deleted accounts: ' || count(*) || coalesce(' (' || string_agg(f.bucket_id || '/' || f.folder, ', ') || ')', '')
    from (select distinct bucket_id, split_part(name, '/', 1) as folder from storage.objects
          where bucket_id in ('avatars', 'banners', 'artist-photos', 'note-photos')) f
    where not exists (select 1 from auth.users a where a.id::text = f.folder)
  union all
  select 7, 'OK', 'Fullest account: ' || coalesce((select max(n) from (select count(*) n from public.notes group by user_id) q), 0) || ' notes, '
         || coalesce((select max(n) from (select count(*) n from public.dayline_items group by user_id) q), 0) || ' to-do items, '
         || coalesce((select max(n) from (select count(*) n from public.playlist_tracks t join public.playlists p on p.id = t.playlist_id group by p.owner) q), 0) || ' songs in playlists'
  union all
  select 8, 'OK', 'Whole database: ' || pg_size_pretty(pg_database_size(current_database()))
) r order by line;
