-- A whole week with 20 invented students, from sign-up to feedback, through the calls the
-- app makes. The clock jumps from one step of the real calendar to the next.
begin;
\ir helpers.psql
select no_plan();

-- Jumps to a moment by moving every time and deadline, then runs the job as the scheduler does.
create function pg_temp.go_to(p_moment timestamptz) returns void language sql as $$
  select pg_temp.advance(id, p_moment - now()) from public.slots;
  select private.tick();
$$;
-- Runs one statement as each student in turn. $1 is the student's number.
create function pg_temp.each(p_people int[], p_sql text) returns void language plpgsql as $$
declare v int;
begin
  foreach v in array p_people loop
    perform pg_temp.act_as(v);
    execute p_sql using v;
    perform pg_temp.act_as_owner();
  end loop;
end $$;
-- Sign-up: 20 students at four universities. 1 to 4 speak only French, 5 to 8 only English,
-- and 16 to 20 want a group of women.
insert into auth.users (id, aud, role, email, email_confirmed_at)
select pg_temp.uid(n), 'authenticated', 'authenticated',
  'student' || n || '@' || (array['umontreal.ca', 'mail.mcgill.ca', 'courrier.uqam.ca', 'live.concordia.ca'])[1 + n % 4], now()
from generate_series(1, 21) n;
select is((select count(*) from auth.users where not is_university_email(email)), 0::bigint, 'every address is known');
select pg_temp.each(array(select generate_series(1, 21)), $$
  select save_profile('Student ' || chr(64 + $1),
    case when $1 <= 4 then '{fr}' when $1 <= 8 then '{en}' else '{fr,en}' end::text[],
    '{}', case when $1 between 5 and 8 then 'en' else 'fr' end, $1 between 16 and 20,
    array['age_18', 'student', 'terms', 'matching'] || case when $1 between 16 and 20 then '{women_only}' else '{}' end::text[],
    'test') $$);
select is((select count(*) from profiles), 21::bigint, 'everyone has a profile');
-- Number 21 is on the team.
insert into admins values (pg_temp.uid(21));
-- 9 and 10 have met before, and 9 blocked 10.
insert into blocks (from_profile, to_profile) values (pg_temp.uid(9), pg_temp.uid(10));

-- Thursday evening: next week's two times are open.
select private.create_slots('2027-02-04 23:00+00');
delete from slot_templates;
create temp table day as
select case when starts_at = min(starts_at) over () then 'thursday' else 'saturday' end as name, id as slot from slots;
grant select on day to authenticated;
-- The numbers of the people who hold a seat of this kind, over all groups of a day.
create function pg_temp.seated(p_day text, variadic p_status text[]) returns int[] language sql as $$
  select coalesce(array_agg(right(mm.profile_id::text, 12)::int order by mm.profile_id), '{}')
  from public.meetup_members mm join public.meetups m on m.id = mm.meetup_id join pg_temp.day d on d.slot = m.slot_id
  where d.name = p_day and mm.status = any (p_status);
$$;
select is((select count(*) from day), 2::bigint, 'two times next week');
select pg_temp.go_to(max(opens_at) + interval '1 minute') from slots;
select pg_temp.each(array(select generate_series(1, 14)), $$
  select save_choices(array(select slot from pg_temp.day where name = 'thursday' or $1 >= 9), '{coffee}') $$);
select pg_temp.each(array(select generate_series(15, 20)), $$
  select save_choices(array(select slot from pg_temp.day where name = 'saturday'), '{coffee}') $$);
select is((select count(*) from availabilities), 26::bigint, 'every choice is saved');

-- Sunday evening: groups are proposed, and nobody sees them yet.
select pg_temp.go_to(max(closes_at) + interval '1 minute') from slots;
create temp table seen (n int, what jsonb);
grant all on seen to authenticated;
select pg_temp.each(array(select generate_series(1, 20)), 'insert into pg_temp.seen select $1, get_groups()');
select is((select count(*) from seen where what <> '[]'), 0::bigint, 'proposals stay with the team');
create temp view party as
select m.id, m.language, m.women_only, array_agg(p.id) as people, count(*) as size,
  bool_and(m.language = any (p.languages)) as all_speak_it, bool_and(pp.women_only = m.women_only) as same_wish
from meetups m join meetup_members mm on mm.meetup_id = m.id and mm.status in ('invited', 'confirmed')
join profiles p on p.id = mm.profile_id join private_preferences pp on pp.profile_id = p.id group by m.id;
select is((select count(*) from party), 4::bigint, 'two groups on Thursday, two on Saturday');
select ok((select bool_and(size between 5 and 6) from party), 'of five or six');
select ok((select bool_and(all_speak_it) from party), 'who share the language of the group');
select ok((select bool_and(same_wish) from party), 'and the same wish about women only');
select is_empty($$ select 1 from party where people @> array[pg_temp.uid(9), pg_temp.uid(10)] $$, 'a block is respected');
select is((select count(*) from availabilities where status = 'open'), 0::bigint, 'everyone has an outcome');

-- The team approves every group.
select pg_temp.act_as_admin(21);
select admin_approve_group((g ->> 'id')::uuid, (g ->> 'place_id')::uuid)
from jsonb_array_elements(admin_overview() -> 'groups') g;
select pg_temp.act_as_owner();
select is((select count(*) from meetups where status = 'approved'), 4::bigint, 'the team approved the groups');

-- Monday noon: invitations. In each group one person says no and one never answers.
select pg_temp.go_to(max(invite_at) + interval '1 minute') from slots;
select is((select count(*) from meetups where status = 'inviting'), 4::bigint, 'invitations are out');
create temp table quiet as
select distinct on (m.id, k) m.id as meetup, mm.profile_id as id, k
from meetups m cross join (values ('no'), ('silent')) as v (k)
join lateral (select profile_id, row_number() over (order by profile_id) as r from meetup_members
  where meetup_id = m.id and status = 'invited') mm on mm.r = case k when 'no' then 1 else 2 end;
grant select on quiet to authenticated;
select pg_temp.each(array(select generate_series(1, 20)), $$
  select respond((g ->> 'id')::uuid, not exists (select 1 from pg_temp.quiet q where q.id = auth.uid() and q.meetup::text = g ->> 'id' and k = 'no'))
  from jsonb_array_elements(get_groups()) g
  where g ->> 'my_status' = 'invited'
    and not exists (select 1 from pg_temp.quiet q where q.id = auth.uid() and q.meetup::text = g ->> 'id' and k = 'silent') $$);
select * from pg_temp.go_to(now() + interval '24 hours 1 minute');
create temp view day_state as
select d.name, m.id, m.status, count(*) filter (where mm.status = 'confirmed') as confirmed,
  count(*) filter (where mm.status = 'invited') as invited
from meetups m join day d on d.slot = m.slot_id join meetup_members mm on mm.meetup_id = m.id group by d.name, m.id;
select is_empty($$ select * from day_state where (confirmed >= 4) <> (status = 'confirmed') $$,
  'a group runs when four said yes, and only then');
select diag(format('%s: %s, %s said yes, %s asked', name, status, confirmed, invited)) from day_state order by name;
select ok((select count(*) >= 2 from day_state where status = 'confirmed'), 'most groups survive a no and a silence');

-- Chat: each confirmed person writes, and reads only their own groups.
create temp table wrote (n int, meetup uuid);
grant all on wrote to authenticated;
select pg_temp.each(array(select generate_series(1, 20)), $$
  with mine as (select (g ->> 'id')::uuid as id from jsonb_array_elements(get_groups()) g
    where g ->> 'my_status' = 'confirmed' and g ->> 'status' = 'confirmed'),
  noted as (insert into pg_temp.wrote select $1, id from mine)
  select send_message(gen_random_uuid(), id, 'Hello from ' || $1) from mine $$);
select is((select count(*) from messages), (select sum(confirmed) from day_state where status = 'confirmed')::bigint,
  'everyone who comes can write');
create temp table can_read (n int, messages bigint);
grant all on can_read to authenticated;
select pg_temp.each(array(select generate_series(1, 20)), 'insert into pg_temp.can_read select $1, count(*) from messages');
select is_empty($$
  select n from can_read where messages <> (select count(*) from messages x
    where x.meetup_id in (select meetup from wrote where wrote.n = can_read.n)) $$, 'and reads only their own groups');

-- Each meetup: people say again that they come, meet, and say who came.
create function pg_temp.run_day(p_day text) returns void language plpgsql as $$
begin
  perform pg_temp.go_to(reconfirm_from + interval '1 minute') from public.slots join pg_temp.day on slot = id where name = p_day;
  perform pg_temp.each(pg_temp.seated(p_day, 'confirmed'), format($q$
    select reconfirm(m.id) from (select (g ->> 'id')::uuid as id, g from jsonb_array_elements(get_groups()) g) m
    where g ->> 'my_status' = 'confirmed' and g ->> 'status' = 'confirmed' and not (g ->> 'reconfirmed')::boolean
      and (g ->> 'starts_at')::timestamptz = (select starts_at from pg_temp.now_day(%L)) $q$, p_day));
  perform pg_temp.go_to(reconfirm_by + interval '1 minute') from public.slots join pg_temp.day on slot = id where name = p_day;
  perform pg_temp.go_to(ends_at + interval '1 minute') from public.slots join pg_temp.day on slot = id where name = p_day;
  perform pg_temp.each(pg_temp.seated(p_day, 'confirmed'), $q$
    select save_feedback(m.id, m.others, m.others, true, '') from (
      select (g ->> 'id')::uuid as id, g, array(select (x ->> 'id')::uuid from jsonb_array_elements(g -> 'members') x
        where x ->> 'id' <> auth.uid()::text) as others from jsonb_array_elements(get_groups()) g) m
    where g ->> 'status' = 'completed' and not (g ->> 'gave_feedback')::boolean $q$);
end $$;
create function pg_temp.now_day(p_day text) returns table (starts_at timestamptz) language sql security definer as $$
  select s.starts_at from public.slots s join pg_temp.day d on d.slot = s.id where d.name = p_day;
$$;
grant execute on function pg_temp.now_day to authenticated;
select pg_temp.run_day('thursday');
select pg_temp.run_day('saturday');
select is((select count(*) from meetups where status not in ('completed', 'cancelled')), 0::bigint, 'the week is over');
select ok((select count(*) >= 2 from meetups where status = 'completed'), 'groups met');
select pg_temp.go_to(max(ends_at) + interval '3 days 1 minute') from slots;
select is((select count(*) from meetup_members mm join meetups m on m.id = mm.meetup_id
  where m.status = 'completed' and mm.status = 'confirmed'), 0::bigint, 'and everyone who came is counted');

select * from finish();
rollback;
