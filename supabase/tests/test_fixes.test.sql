begin;
\ir helpers.psql
select no_plan();
select pg_temp.person(n) from generate_series(1, 6) n;

-- One mailbox, one account, and the address stays.
select is(public.is_university_email('alex@umontreal.ca'), true);
select is(public.is_university_email('alex+2@umontreal.ca'), false, 'a second name for the same mailbox');
select throws_ok($$ update auth.users set email = 'alex@gmail.com' where id = pg_temp.uid(1) $$, 'email_fixed');
select throws_ok($$ update auth.users set email_change = 'alex@gmail.com' where id = pg_temp.uid(1) $$, 'email_fixed');
select lives_ok($$ update auth.users set last_sign_in_at = now() where id = pg_temp.uid(1) $$);

-- Reports.
insert into meetups (id, slot_id, place_id, language, women_only, activity, status)
select pg_temp.uid(100), pg_temp.slot(), (select id from places limit 1), 'fr', false, 'coffee', 'confirmed';
insert into meetup_members (meetup_id, profile_id, status) select pg_temp.uid(100), pg_temp.uid(n), 'confirmed' from generate_series(1, 6) n;
insert into messages (id, meetup_id, profile_id, body) values (pg_temp.uid(200), pg_temp.uid(100), pg_temp.uid(2), 'méchant');
create function pg_temp.report(n int, person uuid, message uuid, details text) returns void language sql as $$
  select public.send_report(pg_temp.uid(n), person, pg_temp.uid(100), message, 'harassment', details, false);
$$;
grant execute on function pg_temp.report to authenticated;
select pg_temp.act_as(2);
select respond(pg_temp.uid(100), false);
select pg_temp.act_as(1);
select lives_ok($$ select pg_temp.report(300, pg_temp.uid(2), pg_temp.uid(200), 'x') $$, 'someone who left can still be reported');
select lives_ok($$ select block_person(pg_temp.uid(2)) $$, 'and blocked');
select throws_ok($$ select pg_temp.report(301, null, null, repeat('a', 4001)) $$, 'bad_report');
select pg_temp.report(302, null, null, repeat('a', 4000));
select lives_ok($$ select add_to_report(pg_temp.uid(302), 'encore') $$, 'a long report can be completed');
select pg_temp.report(n, null, null, '') from generate_series(303, 320) n;
select throws_ok($$ select pg_temp.report(321, null, null, '') $$, 'slow_down');
select lives_ok($$ select pg_temp.report(320, null, null, '') $$, 'sending the same one again is not a new one');
select pg_temp.act_as_owner();
select is((select message_copy from reports where id = pg_temp.uid(300)), 'méchant');

-- A late second answer is emailed too.
insert into admins values (pg_temp.uid(6));
select pg_temp.act_as_admin(6);
select admin_reply(pg_temp.uid(300), 'Merci', false);
select pg_temp.act_as_owner();
update reports set first_reply_at = now() - interval '10 days', replied_at = now() - interval '10 days' where id = pg_temp.uid(300);
select is((select count(*) from private.due_emails() where kind = 'reply'), 0::bigint);
select pg_temp.act_as_admin(6);
select admin_reply(pg_temp.uid(300), 'Autre chose', false);
select pg_temp.act_as_owner();
select is((select count(*) from private.due_emails() where kind = 'reply'), 1::bigint);

-- Requests without an account.
select request_signup_help(n || '@example.com', 'Uni', 'unknown_domain') from generate_series(1, 100) n;
select throws_ok($$ select request_signup_help('101@example.com', 'Uni', 'unknown_domain') $$, 'slow_down');

select * from finish();
rollback;
