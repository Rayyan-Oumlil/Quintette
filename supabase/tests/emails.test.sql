begin;
\ir helpers.psql
select no_plan();
delete from private.emails;

-- 1 to 6 are a group, 7 is on standby, 8 found no group, 9 is an admin.
select pg_temp.person(n) from generate_series(1, 9) n;
insert into admins values (pg_temp.uid(9));
create temp table t as select pg_temp.slot() as slot;
grant select on t to authenticated;
select pg_temp.pick((select slot from t), 1, 2, 3, 4, 5, 6);
select private.run_matching(slot) from t;
create temp table g as select id from meetups;
grant select on g to authenticated;
insert into meetup_members (meetup_id, profile_id, status) select id, pg_temp.uid(7), 'standby' from g;
insert into availabilities (profile_id, slot_id, activities, status) select pg_temp.uid(8), slot, '{coffee}', 'unmatched' from t;

-- What person n would receive now. sending marks everything as received.
create function pg_temp.due(n int) returns text language sql as
$$ select coalesce(string_agg(kind, ',' order by kind), '') from private.unsent_emails() where user_id = pg_temp.uid(n) $$;
create function pg_temp.send_all() returns bigint language sql as
$$ select count(public.email_sent((e ->> 'id')::uuid) is null) from jsonb_array_elements(public.claim_emails(100)) e $$;

select is(pg_temp.due(9), 'approve', 'the team hears that a group waits');
select is(pg_temp.due(1) || pg_temp.due(8), '', 'nobody hears about a group before it is approved');
select is(pg_temp.send_all(), 1::bigint);
select is(pg_temp.due(9), '', 'once');

-- Monday noon, not approved yet: the team hears it again, and 8 hears there is no group.
select pg_temp.advance(slot, '2 days') from t;
select private.tick();
select is(pg_temp.due(9), 'approve_late');
select is(pg_temp.due(8), 'no_group');
update profiles set on_break = true where id = pg_temp.uid(8);
select is(pg_temp.due(8), '', 'not during a break');
select pg_temp.approve_all();
select private.tick();
select is(pg_temp.due(9), '', 'an approved group is no longer late');
select is(pg_temp.due(1), 'invited');
select is(pg_temp.due(7), '', 'standby is not invited');

-- What is handed out.
create temp table batch as select e from jsonb_array_elements(claim_emails(100)) e;
select is(count(*), 6::bigint, 'six invitations') from batch;
select is(e ->> 'to', 'test1@umontreal.ca') from batch where e ->> 'to' like 'test1@%';
select ok(bool_and((e ->> 'deadline')::timestamptz > now() and e ->> 'locale' = 'fr' and e ->> 'time_zone' = 'America/Toronto')) from batch;
select ok(bool_and(not e::text like '%Café Test%'), 'the place is not in the email') from batch;
select is(claim_emails(100), '[]'::jsonb, 'two senders never get the same email');
update private.emails set next_try_at = now() where sent_at is null;
select is(jsonb_array_length(claim_emails(100)), 6, 'an email that failed comes back');
select ok(bool_and(tries = 2 and next_try_at > now() + interval '3 minutes'), 'after a longer wait') from private.emails where sent_at is null;
select email_sent(id) from private.emails;
select is(pg_temp.due(1), '');

-- 1 answers, 2 does not. 3 turned reminders off.
select pg_temp.act_as(3);
select set_email_reminders(false);
select is(get_me() ->> 'email_reminders', 'false');
select pg_temp.act_as_owner();
update meetup_members set status = 'confirmed' where profile_id in (select pg_temp.uid(n) from generate_series(1, 6) n where n not in (2, 3));
update private.emails set sent_at = now() - interval '20 hours';
update meetup_members set respond_by = now() + interval '3 hours' where status = 'invited';
select is(pg_temp.due(1), '');
select is(pg_temp.due(2), 'answer_soon');
select is(pg_temp.due(3), '', 'reminders are off');
update meetup_members set status = 'confirmed' where profile_id in (pg_temp.uid(2), pg_temp.uid(3));
update meetups set status = 'confirmed';

-- The day before.
update slots set reconfirm_from = now() - interval '7 hours' where id = (select slot from t);
select is(pg_temp.due(1), '', 'not in the middle of the night');
update slots set reconfirm_from = now() - interval '8 hours' where id = (select slot from t);
select is(pg_temp.due(1), 'reconfirm');
select pg_temp.act_as(1);
select reconfirm(id) from g;
select pg_temp.act_as_owner();
select is(pg_temp.due(1), '', 'already reconfirmed');

-- Cancelled: everyone who had a seat hears it, whatever their settings.
create temp table before as select * from meetup_members;
select private.cancel_meetup(id) from g;
select is(pg_temp.due(1), 'cancelled');
select is(pg_temp.due(3), 'cancelled', 'even with reminders off');
select is(pg_temp.due(7), '', 'standby had no seat');

-- After the meetup.
update meetups set status = 'completed';
update slots set starts_at = now() - interval '3 hours', ends_at = now() - interval '1 hour',
  closes_at = now() - interval '5 days', reconfirm_by = now() - interval '1 day' where id = (select slot from t);
select is(pg_temp.due(1), 'feedback');
select pg_temp.act_as(1);
select save_feedback(id, '{}', '{}', true, '') from g;
select pg_temp.act_as_owner();
select is(pg_temp.due(1), '', 'feedback given');
update profiles set paused_until = now() + interval '28 days' where id = pg_temp.uid(4);
select is(pg_temp.due(4), 'feedback,paused');
update profiles set suspended_at = now() where id = pg_temp.uid(4);
select is(pg_temp.due(4), 'suspended', 'a suspended person hears only that');

-- Reports.
select pg_temp.send_all();
insert into admins values (pg_temp.uid(2));
create temp table r (n int, id uuid default gen_random_uuid());
insert into r (n) values (1), (2);
grant select on r to authenticated;
insert into reports (id, from_profile, about_profile, reason, details, created_at)
select id, pg_temp.uid(1), pg_temp.uid(2), case n when 1 then 'threat' else 'other' end, 'Détails secrets', now() from r;
select is(pg_temp.due(9), 'report,report', 'the team hears about each report');
select is(pg_temp.due(2), '', 'the person named does not');
select is(claim_emails(1) -> 0 ->> 'kind', 'report', 'reports go first');
select ok(not claim_emails(100)::text like '%secret%', 'the email does not say what was written');
select is((select count(*) from private.emails where kind = 'report'), 2::bigint);
select email_sent(id) from private.emails;
update reports set created_at = now() - interval '6 hours';
select is(pg_temp.due(9), 'report_late', 'an urgent report that waits is announced again');
select pg_temp.act_as_admin(9);
select admin_reply(id, 'Merci.', false) from r where n = 1;
select is(admin_overview() ->> 'unsent_emails', '1');
select pg_temp.act_as_owner();
select is(pg_temp.due(9), '');
select is(pg_temp.due(1), 'reply');
select pg_temp.send_all();
select pg_temp.act_as_admin(9);
select admin_reply(id, 'Merci encore.', true) from r where n = 1;
select pg_temp.act_as_owner();
select is(pg_temp.due(1), 'reply', 'a new answer is announced too');

-- Only the server sends, and nothing breaks before sending is set up.
select pg_temp.act_as(1);
select throws_ok('select claim_emails(1)', '42501');
select throws_ok('select email_sent(gen_random_uuid())', '42501');
select pg_temp.act_as_owner();
delete from vault.secrets where name like 'send_emails%';
select lives_ok('select private.send_emails()');
delete from auth.users where id = pg_temp.uid(1);
select is_empty($$ select 1 from private.emails where user_id = pg_temp.uid(1) $$);

select * from finish();
rollback;
