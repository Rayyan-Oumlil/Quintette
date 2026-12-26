begin;
\ir helpers.psql
select no_plan();
delete from private.emails;

select pg_temp.person(n) from generate_series(1, 7) n;
create function pg_temp.token(n int) returns text language sql as $$ select lpad(n::text, 64, 'a') $$;
insert into auth.sessions (id, user_id, created_at, updated_at) select pg_temp.uid(100 + n), pg_temp.uid(n), now(), now() from generate_series(1, 7) n;
-- Person n on a phone, in their own session.
create function pg_temp.on_phone(n int) returns void language plpgsql as $$
begin
  perform pg_temp.act_as(n);
  perform set_config('request.jwt.claims', json_build_object('sub', pg_temp.uid(n), 'role', 'authenticated',
    'session_id', pg_temp.uid(100 + n))::text, true);
end $$;
create function pg_temp.due(n int) returns text language sql as
$$ select coalesce(string_agg(kind, ',' order by kind), '') from private.unsent_pushes() where user_id = pg_temp.uid(n) $$;
grant execute on all functions in schema pg_temp to authenticated;

create temp table t as select pg_temp.slot() as slot;
select pg_temp.pick((select slot from t), 1, 2, 3, 4, 5, 6);
select private.run_matching(slot) from t;
create temp table g as select id from meetups;
grant select on g to authenticated;

-- 1 has notifications before the invitation, 2 turns them on after it.
select pg_temp.on_phone(1);
select throws_ok($$ select save_device('not a token', true) $$, 'bad_device');
select save_device(pg_temp.token(1), true);
select pg_temp.act_as_owner();
select pg_temp.approve_all();
select pg_temp.advance(slot, '2 days') from t;
select private.tick();
select is(pg_temp.due(1), 'invited');
select is(pg_temp.due(2), '', 'no phone, nothing to send');
select pg_temp.on_phone(2);
select save_device(pg_temp.token(2), true);
select pg_temp.act_as_owner();
select is(pg_temp.due(2), '', 'what the app already shows is not announced');

-- The choice about emails does not touch the phone, and the other way round.
update profiles set email_reminders = false where id = pg_temp.uid(1);
select is(pg_temp.due(1), 'invited');
select is((select count(*) from private.due_emails() where user_id = pg_temp.uid(1)), 0::bigint);
select is((select count(*) from private.due_emails() where user_id = pg_temp.uid(3)), 1::bigint);

create temp table batch as select claim_pushes(100) as b;
select is(jsonb_array_length(b -> 'pushes'), 1) from batch;
select is(b #>> '{pushes,0,tokens,0}', pg_temp.token(1)) from batch;
select ok(not b::text like '%Café Test%' and not b::text like '%umontreal%', 'no place and no address') from batch;
select is(jsonb_array_length(claim_pushes(100) -> 'pushes'), 0, 'two senders never get the same one');
update private.pushes set next_try_at = now() where sent_at is null;
select is(jsonb_array_length(claim_pushes(100) -> 'pushes'), 1, 'one that failed comes back');
select push_sent(id, '{}') from private.pushes where sent_at is null;
select is(pg_temp.due(1), '', 'once');

-- The proof for Apple is kept for 45 minutes.
select ok(claim_pushes(1) -> 'auth' = 'null'::jsonb);
select save_push_auth('one');
select save_push_auth('two');
select is(claim_pushes(1) ->> 'auth', 'two');
update private.push_auth set made_at = now() - interval '46 minutes';
select ok(claim_pushes(1) -> 'auth' = 'null'::jsonb);

-- The last call counts from the notification too.
update private.pushes set sent_at = now() - interval '20 hours';
update meetup_members set respond_by = now() + interval '3 hours' where status = 'invited';
select is(pg_temp.due(1), 'answer_soon');
update meetup_members set status = 'confirmed' where status = 'invited';
update meetups set status = 'confirmed';
select is(pg_temp.due(1), '');

-- Messages: 1 writes, 2 hears about it, 1 does not.
insert into messages (id, meetup_id, profile_id, body) select gen_random_uuid(), id, pg_temp.uid(1), 'Salut' from g;
select is(pg_temp.due(1), '');
select is(pg_temp.due(2), 'message');
select push_sent(id, '{}') from (select (p ->> 'id')::uuid as id from jsonb_array_elements(claim_pushes(100) -> 'pushes') p) x;
insert into messages (id, meetup_id, profile_id, body) select gen_random_uuid(), id, pg_temp.uid(3), 'Allo' from g;
select is(pg_temp.due(2), '', 'one an hour for a group');
delete from private.pushes where kind = 'message';
select is(pg_temp.due(2), 'message');
insert into blocks (from_profile, to_profile) values (pg_temp.uid(2), pg_temp.uid(3)), (pg_temp.uid(2), pg_temp.uid(1));
select is(pg_temp.due(2), '', 'nothing from a blocked person');
delete from blocks;
select pg_temp.on_phone(2);
select save_device(pg_temp.token(2), false);
select pg_temp.act_as_owner();
select is(pg_temp.due(2), '', 'messages turned off');

-- Cancelled is announced. Trouble with the account is not shown on a locked screen.
update profiles set paused_until = now() + interval '28 days' where id = pg_temp.uid(1);
select private.cancel_meetup(id) from g;
select is(pg_temp.due(1), 'cancelled');

-- What Apple no longer knows, turning off, signing out, deleting the account.
select push_sent(gen_random_uuid(), array[pg_temp.token(1)]);
select is(pg_temp.due(1), '');
select pg_temp.on_phone(3);
select save_device(pg_temp.token(3), true);
select ok(export_my_data()::text like '%' || pg_temp.token(3) || '%', 'part of the person''s own data');
select forget_device(pg_temp.token(2));
select forget_device(pg_temp.token(3));
select pg_temp.act_as_owner();
select results_eq('select user_id from private.devices', $$ values (pg_temp.uid(2)) $$, 'only one''s own phone');
delete from auth.sessions where user_id = pg_temp.uid(2);
select is_empty('select 1 from private.live_devices()', 'signed out');
select lives_ok('select private.send_pushes()', 'nothing breaks before Apple is connected');
select is_empty('select 1 from private.devices');

-- A phone that changes hands follows the new person. Five phones at most.
select pg_temp.on_phone(4);
select save_device(pg_temp.token(n), true) from generate_series(11, 17) n;
select pg_temp.on_phone(5);
select save_device(pg_temp.token(17), true);
select pg_temp.act_as_owner();
select is((select count(*) from private.devices where user_id = pg_temp.uid(4)), 4::bigint);
select is((select user_id from private.devices where token = pg_temp.token(17)), pg_temp.uid(5));
delete from auth.users where id = pg_temp.uid(5);
select is_empty($$ select 1 from private.devices where user_id = pg_temp.uid(5) $$);

select pg_temp.act_as(4);
select throws_ok('select claim_pushes(1)', '42501');
select throws_ok('select push_sent(gen_random_uuid(), array[''x''])', '42501');
select throws_ok('select save_push_auth(''x'')', '42501');
select throws_ok('select * from private.devices', '42501');

select * from finish();
rollback;
