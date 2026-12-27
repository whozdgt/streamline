-- Streamline: fourth round of database fixes, from reading how the live database is set up (look.sql, 2026-12-27).
-- Run ONCE: Supabase Dashboard > SQL Editor > New query > paste all of this > Run.
-- Safe to run again. It runs as one transaction: if anything fails, nothing is changed.
-- Needs hardening-3.sql and top_artists.sql to have been run already. It deletes nothing of anyone's.
-- When it's done it shows a small table: every line should start with "OK".

begin;

-- ============ 1. OLD TABLES THE APP DOESN'T USE ============
-- These were made for plans that changed. Nothing in the app touches them, but anyone signed in could still write to
-- them through the API, with no limit, which would get round the limits in hardening-3.sql. Whatever is in them stays,
-- and can still be read, exported and deleted by its owner; nothing new can be added.
do $$
declare t text;
begin
  foreach t in array array['favourites', 'themes', 'user_settings', 'artist_photos'] loop
    if to_regclass('public.' || t) is not null then
      execute format('revoke all on public.%I from anon, authenticated', t);
      execute format('grant select, delete on public.%I to authenticated', t);
    end if;
  end loop;
  for t in select relname from pg_class where relnamespace = 'public'::regnamespace and relkind = 'r' and relname like 'reports\_old\_%' loop
    execute format('revoke all on public.%I from anon, authenticated', t);
  end loop;
end $$;

-- Two functions from the same plans. profile_counts told anyone signed in how many followers any profile has, even a
-- Private one or one that hides its counts; the app's own social_profile checks both.
do $$
begin
  if to_regprocedure('public.profile_counts(uuid)') is not null then
    revoke all on function public.profile_counts(uuid) from public, anon, authenticated;
  end if;
  if to_regprocedure('public.get_shared_playlist(text)') is not null then
    revoke all on function public.get_shared_playlist(text) from public, anon, authenticated;
  end if;
end $$;

-- ============ 2. ONLY THE PERMISSIONS THE APP NEEDS ============
-- Row security already refuses all of this. Taking the permissions away as well means one mistake in a rule later
-- on isn't enough to open anything. (TRUNCATE empties a whole table and isn't covered by row security at all; the API
-- has no way to ask for it, but nobody should hold it.)
revoke all on all tables in schema public from anon;
revoke truncate, references, trigger on all tables in schema public from authenticated;
revoke insert, delete on public.profiles from authenticated;          -- made at sign-up, gone with the account
revoke insert, update on public.follows, public.blocks from authenticated;      -- social_follow, social_respond, social_block
revoke update, delete on public.reports from authenticated;
revoke delete on public.notes, public.study_progress from authenticated;
alter table public.follows alter column status set default 'requested';      -- was 'pending', which isn't a status any more

-- ============ 3. "EXPORT MY DATA" GIVES YOU EVERYTHING ============
-- It was written before to-dos, notes and points were saved to accounts, and left them out.
create or replace function public.export_my_data() returns json
language sql stable security definer set search_path = '' as $$
  select json_build_object(
    'profile', (select row_to_json(p) from public.profiles p where p.id = auth.uid()),
    'playlists', (select coalesce(json_agg(json_build_object('playlist', row_to_json(pl),
        'tracks', (select coalesce(json_agg(row_to_json(t) order by t.position), '[]'::json)
                   from public.playlist_tracks t where t.playlist_id = pl.id))), '[]'::json)
      from public.playlists pl where pl.owner = auth.uid()),
    'notes', (select coalesce(json_agg(row_to_json(n)), '[]'::json) from public.notes n where n.user_id = auth.uid()),
    'to_dos_and_events', (select coalesce(json_agg(row_to_json(i)), '[]'::json) from public.dayline_items i where i.user_id = auth.uid()),
    'points_and_pets', (select data from public.study_progress where user_id = auth.uid()),
    'listening', (select row_to_json(l) from public.now_playing l where l.user_id = auth.uid()),
    'favourites', (select coalesce(json_agg(row_to_json(f)), '[]'::json) from public.favourites f where f.owner = auth.uid()),
    'themes', (select coalesce(json_agg(row_to_json(t)), '[]'::json) from public.themes t where t.owner = auth.uid()),
    'settings', (select data from public.user_settings where owner = auth.uid()),
    'follows', (select coalesce(json_agg(row_to_json(f)), '[]'::json) from public.follows f
                where f.follower = auth.uid() or f.followee = auth.uid()),
    'blocks', (select coalesce(json_agg(row_to_json(b)), '[]'::json) from public.blocks b where b.blocker = auth.uid()),
    'reports_you_made', (select coalesce(json_agg(row_to_json(r)), '[]'::json) from public.reports r where r.reporter = auth.uid()));
$$;
revoke all on function public.export_my_data() from public, anon;
grant execute on function public.export_my_data() to authenticated;

commit;

-- make the API notice the changes straight away
notify pgrst, 'reload schema';

-- ============ HOW IT WENT ============
select * from (
  select 1 as line, case when to_regclass('public.play_counts') is not null
                          and to_regprocedure('public.social_top_artists(uuid,integer)') is not null then 'OK' else 'LOOK' end as result,
         'Top artists are set up' as what
  union all
  select 2, case when count(*) = 0 then 'OK' else 'LOOK' end, 'Old tables that can still be written to: ' || coalesce(string_agg(c.relname, ', '), 'none')
    from pg_class c where c.relnamespace = 'public'::regnamespace and c.relkind = 'r'
      and (c.relname in ('favourites', 'themes', 'user_settings', 'artist_photos') or c.relname like 'reports\_old\_%')
      and (has_table_privilege('authenticated', c.oid, 'insert') or has_table_privilege('authenticated', c.oid, 'update'))
  union all
  select 3, case when count(*) = 0 then 'OK' else 'LOOK' end, 'Tables someone signed out can reach: ' || coalesce(string_agg(c.relname, ', '), 'none')
    from pg_class c where c.relnamespace = 'public'::regnamespace and c.relkind = 'r'
      and has_table_privilege('anon', c.oid, 'select, insert, update, delete, truncate')
  union all
  select 4, case when count(*) = 0 then 'OK' else 'LOOK' end, 'Tables someone signed in could empty: ' || coalesce(string_agg(c.relname, ', '), 'none')
    from pg_class c where c.relnamespace = 'public'::regnamespace and c.relkind = 'r' and has_table_privilege('authenticated', c.oid, 'truncate')
  union all
  select 5, case when pg_get_functiondef('public.export_my_data()'::regprocedure) like '%public.notes%' then 'OK' else 'LOOK' end, 'Export includes notes, to-dos and points'
) r order by line;
