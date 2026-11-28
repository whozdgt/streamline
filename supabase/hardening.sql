-- Streamline: closes holes found in a security review of the live database (2026-11-28).
-- Run ONCE: Supabase Dashboard > SQL Editor > New query > paste all of this > Run.
-- Safe to run again. It runs as one transaction: if anything fails, nothing is changed.
-- Needs supabase/social.sql to have been run already.

begin;

-- ============ 1. FOLLOWS: NO FOLLOWING WITHOUT ASKING ============
-- Two rules from before social.sql were still there. "follows add" let anyone insert a follow straight into the table,
-- status and all, so someone could make themselves an ACCEPTED follower of a Private profile without asking, and then
-- see its bio, banner, playlists and listening. "follows accept" let the person followed rewrite who follows them.
-- Following now only goes through social_follow and social_respond, as social.sql intended.
drop policy if exists "follows add"    on public.follows;
drop policy if exists "follows accept" on public.follows;

-- The old table only allowed the statuses 'pending' and 'accepted', but social_follow writes 'requested' (and the
-- requests list looks for it), so follow requests to Private profiles were failing. Old 'pending' rows become
-- 'requested'. (The old constraint's name isn't known, so any check on the status column is replaced.)
do $$
declare c record;
begin
  for c in select conname from pg_constraint
           where conrelid = 'public.follows'::regclass and contype = 'c' and pg_get_constraintdef(oid) like '%status%' loop
    execute format('alter table public.follows drop constraint %I', c.conname);
  end loop;
end $$;
update public.follows set status = 'requested' where status = 'pending';
alter table public.follows add constraint follows_status_check check (status in ('accepted', 'requested'));

-- ============ 2. BLOCKS: ONLY THROUGH social_block ============
-- An older catch-all rule let people write block rows directly, which skips social_block removing the follows both
-- ways. Seeing and removing your own blocks keep their own rules from social.sql.
drop policy if exists "blocks own" on public.blocks;

-- ============ 3. PROFILES: YOUR @USERNAME CAN'T BE CHANGED THROUGH THE API ============
-- The update rule lets you change your own row, but it covered every column, so anyone could rename their @username
-- to any free name (for example, someone else's old name) by calling the API directly. Sign-in uses the username the
-- account was made with, so a renamed profile would no longer match it. Now only the settings the app edits can change.
revoke update on public.profiles from anon, authenticated;
grant update (display_name, bio, avatar_path, banner_path, visibility, discoverable, show_playlists, show_favourites,
              show_themes, show_now_playing, listening_public, show_counts)
  on public.profiles to authenticated;

-- ============ 4. PICTURES: ONLY YOUR OWN, WITH THE APP'S OWN NAMES ============
-- The banner rule from images.sql was missing, so a profile could point its banner at anyone's file. Both rules now
-- also pin the name to the app's own pattern (<your id>/avatar-<time>.<type>), so it can't hold "../" or other
-- addresses. NOT VALID: these apply to every change from now on, without refusing pictures already set.
alter table public.profiles drop constraint if exists avatar_in_own_folder;
alter table public.profiles add constraint avatar_in_own_folder check (
  avatar_path is null or avatar_path ~ ('^' || id::text || '/avatar-[0-9]+\.(jpg|jpeg|png|webp)$')) not valid;
alter table public.profiles drop constraint if exists banner_in_own_folder;
alter table public.profiles add constraint banner_in_own_folder check (
  banner_path is null or banner_path ~ ('^' || id::text || '/banner-[0-9]+\.(jpg|jpeg|png|webp|gif)$')) not valid;

-- ============ 5. TO-DOS: A SIZE LIMIT ============
-- One to-do's data had no size limit, so the database could be filled with junk through the API.
alter table public.dayline_items drop constraint if exists dayline_items_data_size;
alter table public.dayline_items add constraint dayline_items_data_size check (pg_column_size(data) < 20000) not valid;

commit;

-- make the API notice the changes straight away
notify pgrst, 'reload schema';
