-- Streamline: second round of database fixes, from reading the live functions and triggers (2026-11-28).
-- Run ONCE, after hardening.sql: Supabase Dashboard > SQL Editor > New query > paste all of this > Run.
-- Safe to run again. It runs as one transaction: if anything fails, nothing is changed.

begin;

-- ============ 1. FOLLOW REQUESTS TO PRIVATE PROFILES ============
-- A trigger made before social.sql (follows_before_insert) rewrites every new follow's status, and it wrote the old
-- word 'pending'. So requests to Private profiles were saved as 'pending', which the requests list never shows,
-- and since hardening.sql (which only allows 'accepted' and 'requested') they fail outright. It now writes
-- 'requested', the word social_follow, social_requests and social_respond use.
create or replace function public.follows_set_status()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  new.status := case when (select visibility from public.profiles where id = new.followee) = 'public'
                     then 'accepted' else 'requested' end;
  return new;
end $$;

-- ============ 2. YOUR @USERNAME IS YOUR SIGN-IN NAME ============
-- The app signs you up as <username>@users.invalid and sends the username alongside, and the sign-up trigger
-- took the profile's @username from that second copy without checking it. Calling the sign-up API directly, someone
-- could sign in as one name but show as another (for example "alice" showing as @bob), or take a name the app would
-- refuse. Now a new account only gets a profile when the two agree and the name follows the app's rule
-- (3 to 20 lowercase letters, numbers or _); otherwise the sign-up is refused, and the app says the name can't be used.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = '' as $$
declare u text := lower(split_part(coalesce(new.email, ''), '@', 1));
begin
  if new.email is null
     or lower(new.email) <> u || '@users.invalid'
     or u !~ '^[a-z0-9_]{3,20}$'
     or coalesce(lower(new.raw_user_meta_data ->> 'username'), '') <> u then
    raise exception 'The username must be the sign-in name' using errcode = 'check_violation';
  end if;
  insert into public.profiles (id, username) values (new.id, u);
  return new;
end $$;

-- ...and the sign-in name can't be changed afterwards, or someone could move their sign-in to another free name
-- (taking it from whoever signs up as it later) while keeping their old @username. The app never changes it.
create or replace function public.keep_sign_in_name()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.email is distinct from old.email then
    raise exception 'The sign-in name can''t be changed' using errcode = 'check_violation';
  end if;
  return new;
end $$;
drop trigger if exists on_auth_user_email_change on auth.users;
create trigger on_auth_user_email_change before update of email on auth.users
  for each row execute function public.keep_sign_in_name();

commit;

notify pgrst, 'reload schema';


-- ============ OPTIONAL: CHECK IT WORKED (run on its own, after the part above) ============
-- Makes two pretend accounts, has one ask to follow the other, tries a mismatched sign-up and a sign-in name change,
-- then ends with an error ON PURPOSE so that nothing it made is kept. Read the result from the error message:
-- it should say  requested / true / true.
--
-- do $$
-- declare a uuid := gen_random_uuid(); b uuid := gen_random_uuid(); st text;
--         bad_signup_refused boolean := false; rename_refused boolean := false;
-- begin
--   insert into auth.users (id, email, raw_user_meta_data) values
--     (a, 'zz_test_a@users.invalid', '{"username":"zz_test_a"}'),
--     (b, 'zz_test_b@users.invalid', '{"username":"zz_test_b"}');
--   update public.profiles set visibility = 'private' where id = b;
--   insert into public.follows (follower, followee) values (a, b);
--   select status into st from public.follows where follower = a and followee = b;
--   begin
--     insert into auth.users (id, email, raw_user_meta_data)
--       values (gen_random_uuid(), 'zz_test_c@users.invalid', '{"username":"someone_else"}');
--   exception when others then bad_signup_refused := true;
--   end;
--   begin
--     update auth.users set email = 'zz_test_d@users.invalid' where id = a;
--   exception when others then rename_refused := true;
--   end;
--   raise exception 'TEST RESULT (nothing was saved): follow request = %, mismatched sign-up refused = %, sign-in name change refused = %',
--     st, bad_signup_refused, rename_refused;
-- end $$;
