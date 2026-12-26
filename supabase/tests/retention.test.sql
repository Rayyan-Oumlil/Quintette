begin;
\ir helpers.psql
select no_plan();

-- 1 stopped a year ago, 2 came back, 3 is an admin, 4 is named in an open report, 5 has an open session.
select pg_temp.person(n) from generate_series(1, 5) n;
update profiles set created_at = now() - interval '2 years';
update auth.users set created_at = now() - interval '2 years', last_sign_in_at = now() - interval '11 months 1 day';
insert into admins values (pg_temp.uid(3));
insert into reports (about_profile, reason) values (pg_temp.uid(4), 'other');
insert into auth.sessions (id, user_id, created_at, updated_at, refreshed_at)
values (gen_random_uuid(), pg_temp.uid(5), now() - interval '2 years', now(), (now() - interval '1 day') at time zone 'UTC');

create function pg_temp.warned() returns text language sql as
$$ select coalesce(string_agg(u.email, ',' order by u.email), '') from private.unsent_emails() d join auth.users u on u.id = d.user_id where kind = 'unused' $$;

select is(pg_temp.warned(), 'test1@umontreal.ca,test2@umontreal.ca,test4@umontreal.ca', 'warned after 11 months');
select ok(deadline > now() + interval '29 days', 'with a month to come back') from private.due_emails() where kind = 'unused' and user_id = pg_temp.uid(1);
select private.forget_unused(now() + interval '2 months');
select is((select count(*) from profiles), 5::bigint, 'nobody is deleted without a warning');

select claim_emails(100);
select private.forget_unused(now() + interval '2 months');
select is((select count(*) from profiles), 5::bigint, 'or when the warning did not go out');
select email_sent(id) from private.emails;
select is(pg_temp.warned(), '', 'one warning');
select private.forget_unused(now() + interval '27 days');
select is((select count(*) from profiles), 5::bigint, 'not before the date in the warning');

update auth.users set last_sign_in_at = now() where id = pg_temp.uid(2);
select private.forget_unused(now() + interval '32 days');
select results_eq('select id from profiles order by id',
  $$ select pg_temp.uid(n) from generate_series(2, 5) n $$, 'only the unused account is gone');
select is_empty($$ select 1 from auth.users where id = pg_temp.uid(1) $$);
update reports set status = 'closed', closed_at = now();
select private.forget_unused(now() + interval '32 days');
select is_empty($$ select 1 from profiles where id = pg_temp.uid(4) $$, 'an open report was the only reason to wait');

-- Unfinished sign-ups and requests for help.
insert into auth.users (id, aud, role, email, created_at, confirmation_sent_at) values
  (pg_temp.uid(11), 'authenticated', 'authenticated', 'a@uqam.ca', now() - interval '8 days', now() - interval '8 days'),
  (pg_temp.uid(12), 'authenticated', 'authenticated', 'b@uqam.ca', now() - interval '8 days', now() - interval '1 day'),
  (pg_temp.uid(13), 'authenticated', 'authenticated', 'c@uqam.ca', now() - interval '8 days', null);
insert into admins values (pg_temp.uid(13));
insert into signup_requests (email, university, kind, created_at) values
  ('old@example.com', 'x', 'no_email_yet', now() - interval '91 days'), ('new@example.com', 'x', 'no_email_yet', now() - interval '89 days');
select private.forget_unused();
select results_eq($$ select email::text from auth.users where email like '%uqam.ca' order by email $$,
  array['b@uqam.ca', 'c@uqam.ca'], 'an unfinished sign-up lasts 7 days');
select results_eq('select email from signup_requests', array['new@example.com']);

select pg_temp.act_as(2);
select ok(export_my_data() ? 'emails', 'the copy of my data lists emails');
select delete_my_account();
select pg_temp.act_as_owner();
select is_empty($$ select 1 from auth.users where id = pg_temp.uid(2) $$);

-- The sign-in log.
insert into auth.audit_log_entries (id, instance_id, payload, created_at, ip_address) values
  (gen_random_uuid(), gen_random_uuid(), '{"n": "old"}', now() - interval '31 days', ''),
  (gen_random_uuid(), gen_random_uuid(), '{"n": "new"}', now() - interval '29 days', '');
select private.forget_sign_ins();
select results_eq($$ select payload ->> 'n' from auth.audit_log_entries $$, array['new'], 'the sign-in log lasts 30 days');

select * from finish();
rollback;
