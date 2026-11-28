-- Streamline: top artists that are the same on all your devices, and a choice of who else may see them.
-- Run ONCE: Supabase Dashboard > SQL Editor > New query > paste all of this > Run.
-- Safe to run again. It runs as one transaction: if anything fails, nothing is changed.
-- Needs supabase/social.sql (and hardening.sql) to have been run already.

begin;

-- ============ 1. WHO MAY SEE YOUR TOP ARTISTS ============
-- 'everyone': anyone signed in to Streamline (except people either of you blocked).
-- 'friends':  people you follow who also follow you (both accepted).
-- 'nobody':   only you.
-- New and existing profiles start at 'friends'; each person changes it on their profile page.
alter table public.profiles add column if not exists top_artists text not null default 'friends';
alter table public.profiles drop constraint if exists profiles_top_artists_check;
alter table public.profiles add constraint profiles_top_artists_check check (top_artists in ('everyone', 'friends', 'nobody'));

-- When you clear your play history, your other devices see this and forget their plays from before it.
alter table public.profiles add column if not exists plays_cleared_at timestamptz;

-- hardening.sql lets the app change only certain profile settings; these two join them.
grant update (top_artists, plays_cleared_at) on public.profiles to authenticated;

-- ============ 2. PLAY COUNTS ============
-- One row per device, artist and day (UTC): how many times you played that artist that day on that device. Only the
-- last four weeks are kept day by day; everything older is added up in one row per artist dated 2000-01-01. No song
-- titles and no times of day are stored. Each device writes only its own rows, so two devices never count a play twice.
create table if not exists public.play_counts (
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  device  text not null check (device ~ '^[0-9a-f]{32}$'),
  day     date not null check (day >= date '2000-01-01'),
  artist  text not null check (char_length(artist) between 1 and 200),
  plays   int  not null check (plays between 1 and 1000000),
  primary key (user_id, device, day, artist)
);

alter table public.play_counts enable row level security;
drop policy if exists "play counts own" on public.play_counts;
create policy "play counts own" on public.play_counts for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
revoke all on public.play_counts from anon;
grant select, insert, update, delete on public.play_counts to authenticated;

-- A ceiling, so the table can't be filled with junk through the API. Someone with thousands of artists on three
-- devices stays far below it.
create or replace function public.play_counts_cap() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if (select count(*) from public.play_counts where user_id = new.user_id) >= 50000 then
    raise exception 'too many play counts for one account';
  end if;
  return new;
end $$;
revoke all on function public.play_counts_cap() from public, anon, authenticated;
drop trigger if exists play_counts_cap on public.play_counts;
create trigger play_counts_cap before insert on public.play_counts
  for each row execute function public.play_counts_cap();

-- ============ 3. SEEING SOMEONE'S TOP ARTISTS ============
create or replace function public.are_friends(a uuid, b uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.follows where follower = a and followee = b and status = 'accepted')
     and exists (select 1 from public.follows where follower = b and followee = a and status = 'accepted');
$$;
revoke all on function public.are_friends(uuid, uuid) from public, anon, authenticated;

-- The 12 artists `uid` played most: in the last `days` days (today included), or all time when days is 0.
-- Empty unless it's you, or their setting lets you see them and neither of you blocked the other.
create or replace function public.social_top_artists(uid uuid, days int default 0) returns table (artist text, plays int)
language sql stable security definer set search_path = public as $$
  select min(c.artist), sum(c.plays)::int
  from public.play_counts c
  join public.profiles p on p.id = c.user_id
  where c.user_id = uid
    and auth.uid() is not null
    and (uid = auth.uid() or (
      not public.is_blocked(auth.uid(), uid) and (
        p.top_artists = 'everyone'
        or (p.top_artists = 'friends' and public.are_friends(auth.uid(), uid)))))
    and (days <= 0 or c.day >= current_date - (least(days, 3650) - 1))
  group by lower(c.artist)
  order by 2 desc, 1
  limit 12;
$$;
revoke all on function public.social_top_artists(uuid, int) from public, anon;
grant execute on function public.social_top_artists(uuid, int) to authenticated;

commit;

-- make the API notice the changes straight away
notify pgrst, 'reload schema';
