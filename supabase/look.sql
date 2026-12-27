-- Streamline: shows how the database is set up. It only looks: it changes nothing.
-- Supabase Dashboard > SQL Editor > New query > paste all of this > Run, then Export > Copy as CSV (or JSON) and paste
-- that to Claude. It lists tables, rules and functions. It holds no names, passwords, notes or anything else people saved.
-- (It's for the parts that were made before this folder existed: the profiles, playlists and dayline_items tables, and
-- the functions behind "Delete account" and "Export my data".)
select * from (
  select 1 as part, 'table' as kind, c.relname::text as name,
         'row security ' || case when c.relrowsecurity then 'ON' else 'OFF' end || E'\n' ||
         string_agg(a.attname || ' ' || format_type(a.atttypid, a.atttypmod) || case when a.attnotnull then ' not null' else '' end
                    || coalesce(' default ' || pg_get_expr(d.adbin, d.adrelid), ''), E'\n' order by a.attnum) as definition
    from pg_class c join pg_attribute a on a.attrelid = c.oid and a.attnum > 0 and not a.attisdropped
    left join pg_attrdef d on d.adrelid = c.oid and d.adnum = a.attnum
    where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p', 'v', 'm') group by c.oid, c.relname, c.relrowsecurity
  union all
  select 2, 'constraint', conrelid::regclass || ': ' || conname, pg_get_constraintdef(oid) from pg_constraint
    where connamespace = 'public'::regnamespace and conrelid <> 0
  union all
  select 3, 'rule', schemaname || '.' || tablename || ': ' || policyname,
         permissive || ' ' || cmd || ' to ' || array_to_string(roles, ',') || coalesce(E'\nusing ' || qual, '') || coalesce(E'\ncheck ' || with_check, '')
    from pg_policies where schemaname in ('public', 'storage')
  union all
  select 4, 'permission', table_name || ' for ' || grantee, string_agg(privilege_type, ', ' order by privilege_type)
    from information_schema.role_table_grants where table_schema = 'public' and grantee in ('anon', 'authenticated') group by table_name, grantee
  union all
  select 5, 'trigger', tgrelid::regclass || ': ' || tgname, pg_get_triggerdef(oid) from pg_trigger
    where not tgisinternal and tgrelid::regclass::text !~ '^(storage|realtime|vault|supabase)'
  union all
  select 6, 'function', p.oid::regprocedure::text,
         'callable by: ' || concat_ws(', ', case when has_function_privilege('anon', p.oid, 'execute') then 'signed out' end,
                                             case when has_function_privilege('authenticated', p.oid, 'execute') then 'signed in' end) || E'\n' || pg_get_functiondef(p.oid)
    from pg_proc p where p.pronamespace = 'public'::regnamespace and p.prokind in ('f', 'p')
      and not exists (select 1 from pg_depend d where d.objid = p.oid and d.deptype = 'e')
  union all
  select 7, 'bucket', id, 'public: ' || public || ', most ' || coalesce(file_size_limit::text, 'no limit') || ' bytes, ' || coalesce(array_to_string(allowed_mime_types, ','), 'any type')
    from storage.buckets
) r order by part, name;
