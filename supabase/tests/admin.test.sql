begin;
\ir helpers.psql
select no_plan();

-- 1 to 6 are a group, 9 is an admin, 10 is a second admin.
select pg_temp.person(n) from generate_series(1, 10) n;
insert into admins values (pg_temp.uid(9)), (pg_temp.uid(10));
create temp table t as select pg_temp.slot() as slot;
grant select on t to authenticated;
select pg_temp.pick((select slot from t), 1, 2, 3, 4, 5, 6);
select private.run_matching(slot) from t;
create temp table g as select id from meetups;
create temp table r (n int, id uuid default gen_random_uuid());
insert into r (n) values (1), (2), (3);
grant select on g, r to authenticated;
insert into reports (id, from_profile, about_profile, meetup_id, reason, details, message_copy)
select r.id, pg_temp.uid(1), pg_temp.uid(case n when 1 then 2 when 2 then 9 end), g.id,
  case n when 1 then 'threat' when 2 then 'hate' else 'unsafe' end, 'Détails ' || n, 'Copie' from r, g;

-- Every admin function refuses everyone else.
create temp table calls (sql text);
insert into calls values
  ('select admin_overview()'),
  ('select admin_get_report(id) from r where n = 1'),
  ('select admin_reply(id, ''Allo'', true) from r where n = 1'),
  ('select admin_set_suspended(id, true) from r where n = 1'),
  ('select admin_review_message(gen_random_uuid(), true)'),
  ('select admin_save_place(null, ''montreal'', ''a'', ''a'', ''a'', ''a'', '''', '''', ''{coffee}'', true, true)'),
  ('select admin_close_signup_request(gen_random_uuid())'),
  ('select admin_approve_group(id, null) from g'),
  ('select admin_reject_group(id) from g');
grant select on calls to authenticated;
select is_empty($$ select proname from pg_proc where pronamespace = 'public'::regnamespace and proname like 'admin\_%'
  and not exists (select 1 from calls where sql like '%' || proname || '(%') $$, 'every admin function is in this list');
select pg_temp.act_as_admin(1);
select throws_ok(sql, 'P0001', 'not_admin', 'not an admin: ' || sql) from calls;
select ok(not is_admin());
select pg_temp.act_as(9);
select ok(is_admin());
select throws_ok(sql, 'P0001', 'not_admin', 'no second step: ' || sql) from calls;
select throws_ok('select * from moderation_log', '42501');

-- Overview.
select pg_temp.act_as_admin(9);
select is(jsonb_array_length(admin_overview() -> 'groups'), 1, 'the group waits for approval');
select is(jsonb_array_length(admin_overview() -> 'groups' -> 0 -> 'people'), 6);
select is((admin_overview() -> 'groups' -> 0 ->> 'open_reports')::int, 1, 'an open report about a member is flagged');
select is(admin_overview() -> 'totals' ->> 'picked', '6');
select is(jsonb_array_length(admin_overview() -> 'reports'), 2, 'an admin does not see a report about themselves');
select ok(admin_overview() -> 'reports' -> 0 -> 'details' is null, 'the list does not carry what people wrote');
select throws_ok($$ select admin_get_report(id) from r where n = 2 $$, 'no_report');
select throws_ok($$ select admin_reply(id, 'Allo', true) from r where n = 2 $$, 'report_closed');
select throws_ok($$ select admin_set_suspended(id, false) from r where n = 2 $$, 'no_person');
select pg_temp.act_as_admin(10);
select is(admin_get_report(id) ->> 'about', 'TestI', 'another admin sees it') from r where n = 2;

-- Reading and answering.
select pg_temp.act_as_admin(9);
select is(admin_get_report(id) ->> 'details', 'Détails 1') from r where n = 1;
select throws_ok($$ select admin_reply(id, '  ', false) from r where n = 1 $$, 'reply_needed');
select admin_reply(id, 'On regarde.', false) from r where n = 1;
select is((select x ->> 'answered' from jsonb_array_elements(admin_overview() -> 'reports') x
  where x ->> 'reason' = 'threat'), 'true');
select pg_temp.act_as(1);
select ok(get_reports() @> '[{"reply": "On regarde."}]', 'the person who reported reads the reply');

-- Suspension takes the person out of the group and keeps them out.
select pg_temp.act_as_admin(9);
select admin_set_suspended(id, true) from r where n = 1;
select throws_ok($$ select admin_set_suspended(id, true) from r where n = 3 $$, 'no_person');
select is(jsonb_array_length(admin_overview() -> 'groups' -> 0 -> 'people'), 5);
select pg_temp.act_as_owner();
select is(pg_temp.status_of(2, slot), 'cancelled') from t;
update profiles set paused_until = null where id = pg_temp.uid(2);
select ok((select paused_until > now() + interval '1 year' from profiles where id = pg_temp.uid(2)), 'the pause cannot be lifted by accident');
select pg_temp.slot('6 days');
select pg_temp.act_as(2);
select is(get_me() ->> 'suspended', 'true');
select throws_ok($$ select save_choices(array[(get_week() -> 1 ->> 'id')::uuid], '{coffee}') $$, 'paused');

-- A group that lost too many people is not approved.
select pg_temp.act_as_admin(9);
select lives_ok($$ select admin_approve_group(g.id, (admin_overview() -> 'places' -> 0 ->> 'id')::uuid) from g $$, 'five people are enough');
select pg_temp.act_as_owner();
update meetups set status = 'proposed';
update meetup_members set status = 'cancelled' where profile_id = pg_temp.uid(3);
select pg_temp.act_as_admin(9);
select throws_ok($$ select admin_approve_group(g.id, (admin_overview() -> 'places' -> 0 ->> 'id')::uuid) from g $$, 'group_too_small');

-- A suspended person loses the chat, and gets it back.
select pg_temp.act_as_owner();
update meetups set status = 'confirmed', place_id = (select id from places limit 1);
update meetup_members set status = 'confirmed' where profile_id in (pg_temp.uid(2), pg_temp.uid(4));
select ok(private.can_chat(id, pg_temp.uid(4)) and not private.can_chat(id, pg_temp.uid(2))) from g;
select pg_temp.act_as_admin(9);
select admin_set_suspended(id, false) from r where n = 1;
select pg_temp.act_as_owner();
select ok(private.can_chat(id, pg_temp.uid(2))) from g;
select is((select paused_until from profiles where id = pg_temp.uid(2)), null);

-- A person who is suspended in a running group: the group is settled.
update meetup_members set status = 'confirmed' where profile_id in (select pg_temp.uid(n) from generate_series(1, 4) n);
update meetup_members set status = 'cancelled' where profile_id in (pg_temp.uid(5), pg_temp.uid(6));
select pg_temp.act_as_admin(9);
select admin_set_suspended(id, true) from r where n = 1;
select pg_temp.act_as_owner();
select is((select status from meetups), 'cancelled', 'three people left: the group is cancelled');

-- Hidden messages.
update meetups set status = 'confirmed';
create temp table m (n int, id uuid default gen_random_uuid());
insert into m (n) values (1), (2);
grant select on m to authenticated;
insert into messages (id, meetup_id, profile_id, body, hidden_at) select m.id, g.id, pg_temp.uid(4), '', now() from m, g;
insert into private.hidden_messages (message_id, body) select id, 'mot ' || n from m;
select pg_temp.act_as_admin(9);
select is(jsonb_array_length(admin_overview() -> 'messages'), 2);
select admin_review_message(id, n = 1) from m;
select is(admin_overview() -> 'messages', '[]'::jsonb);
select throws_ok($$ select admin_review_message(id, true) from m where n = 2 $$, 'message_reviewed');
select pg_temp.act_as_owner();
select results_eq($$ select x.body, x.hidden_at is null from messages x join m using (id) order by m.n $$,
  $$ values ('mot 1', true), ('', false) $$, 'one is shown, the other stays hidden');

-- Places and requests.
select pg_temp.act_as_admin(9);
select throws_ok($$ select admin_save_place(null, 'montreal', ' ', 'a', 'a', 'a', '', '', '{coffee}', true, false) $$, 'place_incomplete');
select admin_save_place(null, 'montreal', 'Parc Test', 'a', 'a', 'a', '', '', '{walk}', true, false);
select pg_temp.act_as_owner();
select is((select checked_at from places where name = 'Parc Test'), null, 'a new place is not visited yet');
create temp table p as select id from places where name = 'Parc Test';
grant select on p to authenticated;
select pg_temp.act_as_admin(9);
select admin_save_place(id, 'montreal', 'Parc Test', 'a', 'a', 'a', '', '', '{walk}', true, true) from p;
select admin_save_place(id, 'montreal', 'Parc Test 2', 'a', 'a', 'a', '', '', '{walk}', false, false) from p;
select pg_temp.act_as_owner();
select ok(checked_at is not null and not active and name = 'Parc Test 2', 'an edit keeps the last visit') from places join p using (id);
insert into signup_requests (email, university, kind) values ('test@example.com', 'Test', 'no_email_yet');
select pg_temp.act_as_admin(9);
select admin_close_signup_request((admin_overview() -> 'requests' -> 0 ->> 'id')::uuid);
select is(admin_overview() -> 'requests', '[]'::jsonb);

-- Closing, the record, and forgetting after 24 months.
select admin_reply(id, 'C’est réglé.', true) from r where n = 1;
select throws_ok($$ select admin_reply(id, 'Encore', false) from r where n = 1 $$, 'report_closed');
select pg_temp.act_as_owner();
select results_eq($$ select action from moderation_log l join r on r.id = l.report_id where n = 1 order by l.id $$,
  array['opened', 'replied', 'suspended', 'suspension_lifted', 'suspended', 'closed'], 'every action is recorded');
select private.forget_old_reports(now() + interval '23 months');
select is((select count(*) from reports), 3::bigint);
select private.forget_old_reports(now() + interval '25 months');
select is((select count(*) from reports), 2::bigint, 'only the closed report is deleted');

-- Refusing a group.
update meetups set status = 'proposed';
select pg_temp.act_as_admin(9);
select admin_reject_group(id) from g;
select is(admin_overview() -> 'groups', '[]'::jsonb, 'a refused group is gone');

select * from finish();
rollback;
