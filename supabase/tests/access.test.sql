begin;
\ir helpers.psql
select no_plan();

-- Every table is closed unless listed here.
select is_empty($$ select tablename from pg_tables where schemaname in ('public', 'private') and not rowsecurity $$,
  'every table has row-level security');
select results_eq(
  $$ select (table_schema || '.' || table_name || ' ' || privilege_type || ' ' || grantee)::text collate "default"
     from information_schema.role_table_grants
     where table_schema in ('public', 'private') and grantee in ('anon', 'authenticated', 'PUBLIC') $$,
  array['public.messages SELECT authenticated'], 'the app can read one table directly, and write none');
select bag_eq(
  $$ select proname::text from pg_proc where pronamespace = 'public'::regnamespace
     and has_function_privilege('anon', oid, 'execute') $$,
  array['is_university_email', 'request_signup_help'], 'signed-out people can call two functions');
select bag_eq(
  $$ select proname::text from pg_proc where pronamespace = 'private'::regnamespace
     and has_function_privilege('authenticated', oid, 'execute') $$,
  array['can_chat', 'is_blocked'], 'internal functions are closed to the app');
select is_empty(
  $$ select proname from pg_proc where pronamespace in ('public'::regnamespace, 'private'::regnamespace)
     and prosecdef and not coalesce(proconfig::text like '%search_path=%', false) $$,
  'functions with elevated rights fix their search path');

-- A confirmed group: 1 to 6. 7 is a stranger, 8 is on standby.
select pg_temp.person(n) from generate_series(1, 8) n;
create temp table t as select pg_temp.slot() as slot;
grant select on t to authenticated;
select pg_temp.pick((select slot from t), 1, 2, 3, 4, 5, 6);
select private.run_matching(slot) from t;
create temp table g as select id from meetups;
grant select on g to authenticated;
insert into meetup_members (meetup_id, profile_id, status) select id, pg_temp.uid(8), 'standby' from g;
select pg_temp.approve_all();
select pg_temp.advance(slot, '2 days') from t;
select private.tick();

select pg_temp.act_as(8);
select is(get_groups() -> 0 -> 'members', '[]'::jsonb, 'standby does not see names');
select pg_temp.act_as(7);
select is(get_groups(), '[]'::jsonb, 'a stranger sees no group');
select throws_ok($$ select respond(id, true) from g $$, 'group_closed');
select pg_temp.act_as(1);
select is(jsonb_array_length(get_groups() -> 0 -> 'members'), 6, 'an invited person sees the group');
select is(get_groups() -> 0 -> 'place', 'null'::jsonb, 'the exact place waits for a yes');
select throws_ok($$ select send_message(gen_random_uuid(), id, 'Allo') from g $$, 'P0001', 'chat_closed', 'no chat before a yes');

select pg_temp.act_as_owner();
update meetup_members set status = 'confirmed' where status = 'invited';
update meetups set status = 'confirmed';

select pg_temp.act_as(1);
select is(get_groups() -> 0 -> 'place' ->> 'name', 'Café Test', 'a confirmed person sees the place');
select lives_ok($$ select send_message(gen_random_uuid(), id, 'Bonjour') from g $$);
select throws_ok($$ insert into messages (meetup_id, profile_id, body) select id, pg_temp.uid(2), 'faux' from g $$, '42501');
select throws_ok($$ select * from feedback $$, '42501');
select throws_ok($$ select * from profiles $$, '42501');
select throws_ok($$ select * from private_preferences $$, '42501');
select throws_ok($$ select * from reports $$, '42501');
select throws_ok($$ update meetups set place_id = null $$, '42501');
select throws_ok($$ select private.run_matching(slot) from t $$, '42501');
select pg_temp.act_as(2);
select is((select count(*) from messages), 1::bigint, 'the group reads the chat');
select send_message(gen_random_uuid(), id, 'Espèce de SALOPE!') from g;
select pg_temp.act_as(3);
select is((select count(*) from messages where body ilike '%salope%'), 0::bigint, 'a filtered message never shows its text');
select is((select count(*) from messages where hidden_at is not null), 1::bigint, 'it shows as hidden');
select pg_temp.act_as(7);
select is((select count(*) from messages), 0::bigint, 'a stranger cannot read the chat');
select throws_ok($$ select send_report(gen_random_uuid(), pg_temp.uid(1), id, null, 'other', '', false) from g $$, 'not_in_group');
select throws_ok($$ select block_person(pg_temp.uid(1)) $$, 'not_in_group');
select pg_temp.act_as(8);
select is((select count(*) from messages), 0::bigint, 'standby cannot read the chat');

-- Report with a block: evidence is kept, the reporter leaves, nobody is told.
select pg_temp.act_as(3);
select send_report('20000000-0000-4000-8000-000000000001', pg_temp.uid(2), g.id, m.id, 'hate', 'Voir le message', true)
from g, messages m where m.hidden_at is not null;
select is((select count(*) from messages), 0::bigint, 'the person who left no longer reads the chat');
select is(get_reports() -> 0 ->> 'status', 'received');
select is(jsonb_array_length(get_blocked()), 1);
select pg_temp.act_as(2);
select is(get_reports(), '[]'::jsonb, 'the person reported sees nothing');
select is(get_blocked(), '[]'::jsonb);
select pg_temp.act_as_owner();
select is((select message_copy from reports), 'Espèce de SALOPE!', 'the report keeps the original text');
select is((select status from meetup_members where profile_id = pg_temp.uid(3)), 'cancelled');

-- After a block without leaving (for example a past meetup), messages disappear both ways.
insert into blocks (from_profile, to_profile) values (pg_temp.uid(4), pg_temp.uid(1));
select pg_temp.act_as(4);
select is((select count(*) from messages where profile_id = pg_temp.uid(1)), 0::bigint);
select pg_temp.act_as(1);
select send_message(gen_random_uuid(), id, 'Encore moi') from g;
select pg_temp.act_as(4);
select is((select count(*) from messages where profile_id = pg_temp.uid(1)), 0::bigint, 'blocked people do not see each other');

-- A past member loses the chat, and so does everyone after 30 days.
select pg_temp.act_as(5);
select respond(id, false) from g;
select is((select count(*) from messages), 0::bigint, 'a person who cancelled cannot read the chat');
select pg_temp.act_as_owner();
select pg_temp.advance(slot, '40 days') from t;
select pg_temp.act_as(6);
select is((select count(*) from messages), 0::bigint, 'the chat closes after 30 days');

-- Admin functions need both the role and two-step sign-in.
select throws_ok($$ select admin_reject_group(id) from g $$, 'not_admin');
select pg_temp.act_as_owner();
insert into admins values (pg_temp.uid(6));
select pg_temp.act_as(6);
select throws_ok($$ select admin_reject_group(id) from g $$, 'P0001', 'not_admin', 'an admin without two-step sign-in is refused');

-- Sign-up only with a known university domain.
select pg_temp.act_as_owner();
select is(hook_before_user_created('{"user": {"email": "a@mail.mcgill.ca"}}'), '{}'::jsonb);
select is(hook_before_user_created('{"user": {"email": "a@gmail.com"}}') -> 'error' ->> 'message', 'unknown_domain');
select is(hook_before_user_created('{"user": {"email": "a@notmcgill.ca"}}') -> 'error' ->> 'message', 'unknown_domain');
select is(hook_before_user_created('{"user": {"email": "a@mcgill.ca.evil.com"}}') -> 'error' ->> 'message', 'unknown_domain');

select * from finish();
rollback;
