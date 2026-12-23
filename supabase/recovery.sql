-- Streamline: recovery codes, so a forgotten password can be reset without an email address.
-- Run ONCE: Supabase Dashboard > SQL Editor > New query > paste all of this > Run.
-- Safe to run again. It runs as one transaction: if anything fails, nothing is changed.
--
-- How it works: the app shows a code like K7Q2-9XMD-4TRP-WN8C once (at sign-up, or when you make a new one on your
-- profile page). The database keeps only a bcrypt hash of it, like a password, so nobody reading the database can use
-- it. "Forgot password?" sends your username, the code and a new password; if the code is right, the password is
-- changed, you're signed out everywhere else, and the code is used up (the app makes you a new one).
-- Five wrong codes an hour for one username from one internet address, or ten a minute from one address, and it waits.
-- (hardening-3.sql has the reasons.)

begin;

create extension if not exists pgcrypto with schema extensions;

-- ============ TABLES (nobody reads these through the API; only the functions below) ============
create table if not exists public.recovery_codes (
  user_id    uuid primary key references auth.users(id) on delete cascade,
  code_hash  text not null,
  created_at timestamptz not null default now()
);
alter table public.recovery_codes enable row level security;
revoke all on public.recovery_codes from anon, authenticated;

create table if not exists public.recovery_attempts (
  username text not null,
  at       timestamptz not null default now()
);
create index if not exists recovery_attempts_username_idx on public.recovery_attempts (username, at);
create index if not exists recovery_attempts_at_idx on public.recovery_attempts (at);
alter table public.recovery_attempts enable row level security;
revoke all on public.recovery_attempts from anon, authenticated;

-- where a try came from: a scrambled form of the internet address, kept for about a day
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

-- ============ MAKING A CODE (signed in, with your password) ============
-- Asking for the password means someone holding a signed-in phone can't quietly make themselves a way back in.
-- Returns {"code": the new code (shown once)}, {"code": null} for a wrong password, or raises 'too_many_tries'.
-- (Every function here answers with a JSON object, which the app reads more easily than a bare value.)
create or replace function public.make_recovery_code(password text) returns jsonb
language plpgsql volatile security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  h text;
  abc constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';      -- no I, O, 0 or 1, which are easy to mix up
  b bytea;
  code text := '';
begin
  if me is null then raise exception 'not_signed_in'; end if;
  delete from public.recovery_attempts where at < now() - interval '1 day';
  if (select count(*) from public.recovery_attempts where username = 'id:' || me and at > now() - interval '1 hour') >= 5 then
    raise exception 'too_many_tries';
  end if;
  select encrypted_password into h from auth.users where id = me;
  if h is null or password is null or extensions.crypt(password, h) <> h then
    insert into public.recovery_attempts (username) values ('id:' || me);
    -- not an exception: that would undo the line above
    return jsonb_build_object('code', null);
  end if;
  b := extensions.gen_random_bytes(16);
  for i in 0..15 loop
    code := code || substr(abc, get_byte(b, i) % 32 + 1, 1);
  end loop;
  insert into public.recovery_codes (user_id, code_hash) values (me, extensions.crypt(code, extensions.gen_salt('bf', 8)))
    on conflict (user_id) do update set code_hash = excluded.code_hash, created_at = now();
  return jsonb_build_object('code', substr(code, 1, 4) || '-' || substr(code, 5, 4) || '-' || substr(code, 9, 4) || '-' || substr(code, 13, 4));
end $$;

-- {"made": when your current code was made, or null if you don't have one}
create or replace function public.recovery_code_made() returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('made', (select created_at from public.recovery_codes where user_id = auth.uid()));
$$;

-- ============ USING A CODE (signed out) ============
-- Returns {"result": ...}: 'ok', 'wrong' (no such username, no code, or the wrong code: the same answer for all three, so it can't
-- be used to find out who has an account), 'weak' (the new password is under 8 or over 72 characters),
-- 'too_many' (five wrong tries for this username in the last hour) or 'busy' (too many tries in the last minute).
create or replace function public.reset_password_with_code(uname text, code text, new_password text) returns jsonb
language plpgsql volatile security definer set search_path = '' as $$
declare
  r text := public.reset_password_with_code_(uname, code, new_password);
begin
  return jsonb_build_object('result', r);
end $$;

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

-- ============ WHO MAY CALL WHAT ============
revoke all on function public.make_recovery_code(text)                    from public, anon;
revoke all on function public.recovery_code_made()                        from public, anon;
revoke all on function public.reset_password_with_code(text, text, text)  from public;
revoke all on function public.reset_password_with_code_(text, text, text) from public, anon, authenticated;
grant execute on function public.make_recovery_code(text)                 to authenticated;
grant execute on function public.recovery_code_made()                     to authenticated;
grant execute on function public.reset_password_with_code(text, text, text) to anon, authenticated;

commit;

notify pgrst, 'reload schema';
