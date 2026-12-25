begin;
\ir helpers.psql
select no_plan();
select pg_temp.person(n) from generate_series(1, 8) n;
create temp table t as select pg_temp.slot() as slot;
grant select on t to authenticated;

-- Picking a time.
select pg_temp.act_as(1);
select lives_ok($$ select save_choices(array[slot], '{coffee}') from t $$);
select is(get_week() -> 0 ->> 'status', 'open');
select lives_ok($$ select save_choices('{}', '{}') $$, 'a choice can be removed');
select is(get_week() -> 0 ->> 'status', null);
select set_break(true);
select throws_ok($$ select save_choices(array[slot], '{coffee}') from t $$, 'paused');
select set_break(false);
select pg_temp.act_as_owner();
select pg_temp.pick((select slot from t), 1, 2, 3, 4, 5, 6, 7, 8);
select pg_temp.advance(slot, '1 day 1 minute') from t;
select pg_temp.act_as(1);
select throws_ok($$ select save_choices(array[slot], '{coffee}') from t $$, 'slot_closed');

-- Matching, then nothing until a human approves.
select pg_temp.act_as_owner();
select private.tick();
create temp table g as select id from meetups;
grant select on g to authenticated;
select is((select count(*) from g), 1::bigint);
select is((select count(*) from meetup_members where status = 'standby'), 2::bigint);
select pg_temp.act_as(1);
select is(get_groups(), '[]'::jsonb, 'a proposed group is not visible');
select is(get_week() -> 0 ->> 'status', 'open', 'nor is the match');
select pg_temp.act_as_owner();
select throws_ok($$ select private.approve_group(id, gen_random_uuid()) from g $$, 'place_not_checked');
select pg_temp.approve_all();
select private.tick();
select is((select status from meetups), 'approved', 'invitations wait for Monday noon');
select pg_temp.advance(slot, '1 day') from t;
select private.tick();
select is((select status from meetups), 'inviting');

-- Seats: who said what is found from the group itself, because matching picks the six.
create temp table seat as
select (row_number() over (partition by status order by profile_id))::int as k, status,
  right(profile_id::text, 12)::int as n from meetup_members;
grant select on seat to authenticated;
create function pg_temp.answer(k int, yes boolean) returns void language plpgsql as $$
declare v int := (select s.n from pg_temp.seat s where s.k = answer.k and s.status = 'invited');
begin
  perform pg_temp.act_as(v);
  perform public.respond((select id from pg_temp.g), yes);
  perform pg_temp.act_as_owner();
end $$;
select pg_temp.answer(1, true); select pg_temp.answer(2, true); select pg_temp.answer(3, true);
select is((select status from meetups), 'inviting', 'three is not enough');
select pg_temp.answer(4, true);
select is((select status from meetups), 'confirmed', 'four opens the group');
select pg_temp.answer(5, false);
select is((select count(*) from meetup_members where status = 'invited'), 2::bigint, 'standby gets the free seat');
select pg_temp.advance(slot, '25 hours') from t;
select private.tick();
select is((select count(*) from meetup_members where status = 'expired'), 2::bigint, 'no answer frees the seat');
select is((select count(*) from meetup_members where status = 'standby'), 0::bigint);

-- The day before: people who do not reconfirm lose the seat.
select pg_temp.act_as_owner();
select pg_temp.advance(slot, '6 hours') from t;
update meetup_members set status = 'confirmed', reconfirmed_at = null
where status = 'invited';
select is((select count(*) from meetup_members where status = 'confirmed'), 5::bigint);
do $$ declare r record; begin
  for r in select right(profile_id::text, 12)::int as n from public.meetup_members where status = 'confirmed' order by 1 limit 4 loop
    perform pg_temp.act_as(r.n);
    perform public.reconfirm((select id from pg_temp.g));
    perform pg_temp.act_as_owner();
  end loop;
end $$;
select pg_temp.advance(slot, '1 day') from t;
select private.tick();
select is((select count(*) from meetup_members where status = 'confirmed'), 4::bigint);
select is((select status from meetups), 'confirmed');

-- The meetup, feedback and attendance.
select pg_temp.advance(slot, '1 day') from t;
select private.tick();
select is((select status from meetups), 'completed');
create temp table p as select (row_number() over (order by profile_id))::int as k, profile_id as id,
  right(profile_id::text, 12)::int as n from meetup_members where status = 'confirmed';
grant select on p to authenticated;
do $$ declare r record; begin
  for r in select * from pg_temp.p where k < 4 loop
    perform pg_temp.act_as(r.n);
    -- Everyone says person 4 was missing. 1 and 2 like each other. 3 likes 1, one way.
    perform public.save_feedback((select id from pg_temp.g),
      (select array_agg(id) from pg_temp.p where k < 4 and k <> r.k),
      (select coalesce(array_agg(id), '{}') from pg_temp.p where (r.k, k) in ((1, 2), (2, 1), (3, 1))), true, '');
    perform pg_temp.act_as_owner();
  end loop;
end $$;
select pg_temp.advance(slot, '3 days') from t;
select private.tick();
select is((select count(*) from meetup_members where status = 'attended'), 3::bigint);
select is((select mm.status from meetup_members mm join p on p.id = mm.profile_id where k = 4), 'no_show');
select is((select paused_until from profiles join p using (id) where k = 4), null, 'one no-show does not pause');

-- "See again" shows only when it is mutual.
create temp table t2 as select pg_temp.slot('7 days') as slot;
insert into meetups (slot_id, place_id, language, women_only, activity, status, previous_meetup_id)
select t2.slot, (select id from places limit 1), 'fr', false, 'coffee', 'inviting', g.id from t2, g;
insert into meetup_members (meetup_id, profile_id, status, respond_by)
select m.id, p.id, 'invited', now() + interval '1 hour' from meetups m join t2 on t2.slot = m.slot_id, p where k < 4;
select pg_temp.act_as((select n from p where k = 1));
select is(jsonb_array_length(get_groups() -> 0 -> 'mutual'), 1);
select pg_temp.act_as((select n from p where k = 3));
select is(get_groups() -> 0 -> 'mutual', '[]'::jsonb, 'a one-way answer stays private');

-- Contesting clears the no-show. A second no-show pauses.
select pg_temp.act_as((select n from p where k = 4));
select contest_no_show(id) from g;
select pg_temp.act_as_owner();
select is((select mm.status from meetup_members mm join p on p.id = mm.profile_id join g on g.id = mm.meetup_id where k = 4), 'confirmed');

-- Losing people below four, with nobody on standby, cancels the group.
insert into meetups (slot_id, place_id, language, women_only, activity, status)
select pg_temp.slot('9 days'), (select id from places limit 1), 'fr', false, 'walk', 'confirmed';
insert into meetup_members (meetup_id, profile_id, status)
select m.id, pg_temp.uid(n), 'confirmed' from meetups m, generate_series(1, 4) n where activity = 'walk';
create temp table w as select id from meetups where activity = 'walk';
grant select on w to authenticated;
update profiles set priority = 0;
select pg_temp.act_as(1);
select respond(id, false) from w;
select is((select x ->> 'status' from jsonb_array_elements(get_groups()) x, w where x ->> 'id' = w.id::text), 'cancelled');
select pg_temp.act_as_owner();
select is((select sum(priority) from profiles), 3::bigint, 'the three others go first next week');

-- Times are right in each city, and when clocks change (March 14, 2027).
update cities set status = 'open' where id in ('halifax', 'vancouver');
insert into slot_templates select c, 6, '14:00', '16:00' from unnest(array['halifax', 'vancouver']) c;
truncate slots cascade;
select private.create_slots('2027-03-11 20:00+00');
select results_eq(
  $$ select city_id, to_char(starts_at at time zone 'UTC', 'YYYY-MM-DD HH24:MI') from slots order by 1, 2 $$,
  $$ values ('halifax', '2027-03-20 17:00'), ('montreal', '2027-03-18 21:30'),
            ('montreal', '2027-03-20 18:00'), ('vancouver', '2027-03-20 21:00') $$);
select results_eq(
  $$ select distinct to_char(closes_at at time zone 'UTC', 'YYYY-MM-DD HH24:MI') from slots where city_id = 'montreal' $$,
  $$ values ('2027-03-15 00:00') $$, 'Sunday 8 p.m. after the clocks move');
select private.create_slots('2027-03-24 20:00+00');
select is_empty($$ select 1 from slots where starts_at > '2027-03-28' $$,
  'next week stays hidden before Thursday');

-- A group nobody approves in time disappears, and its people hear there is no group.
truncate slots cascade;
insert into meetups (slot_id, language, women_only, activity) select pg_temp.slot('20 hours'), 'fr', false, 'coffee';
insert into availabilities (profile_id, slot_id, status) select pg_temp.uid(1), slot_id, 'matched' from meetups;
insert into meetup_members (meetup_id, profile_id, status) select id, pg_temp.uid(1), 'invited' from meetups;
select private.tick();
select pg_temp.act_as(1);
select is(get_groups(), '[]'::jsonb);
select is(get_week() -> 0 ->> 'status', 'unmatched');
select pg_temp.act_as_owner();

select * from finish();
rollback;
