begin;
\ir helpers.psql
select no_plan();

-- The example from the plan: an English group of six, and Fatou waits.
select pg_temp.person(1, '{fr,en}', 'udem', '{board_games,study_food}');      -- Amira
select pg_temp.person(2, '{en}', 'mcgill', '{board_games,city}');             -- Ben
select pg_temp.person(3, '{fr,en}', 'uqam', '{city,study_food}');             -- Chloé
select pg_temp.person(4, '{en,es}', 'concordia', '{study_food,sports}');      -- Diego
select pg_temp.person(5, '{en}', 'mcgill', '{board_games,study_food}');       -- Emi
select pg_temp.person(6, '{fr}', 'udem', '{study_food,city}');                -- Fatou
select pg_temp.person(7, '{fr,en}', 'poly', '{board_games,sports}');          -- Gaël
create temp table t as select pg_temp.slot() as slot;
select pg_temp.pick((select slot from t), 1, 2, 3, 4, 5, 6, 7);
select is(private.run_matching(slot), 1) from t;
select is((select language from meetups), 'en');
select is((select count(*) from meetup_members where status = 'invited'), 6::bigint);
select is((select status from availabilities where profile_id = pg_temp.uid(6)), 'unmatched');
select is((select priority from profiles where id = pg_temp.uid(6)), 1, 'the person left out goes first next time');
select is((select score from pg_temp.pairs where a = pg_temp.uid(1) and b = pg_temp.uid(5))::int, 3);
select is(private.run_matching(slot), 0, 'a slot is matched once') from t;

-- Ten people make two groups of five.
select pg_temp.person(n) from generate_series(8, 17) n;
update t set slot = pg_temp.slot('6 days');
select pg_temp.pick((select slot from t), 8, 9, 10, 11, 12, 13, 14, 15, 16, 17);
select is(private.run_matching(slot), 2, 'ten people make two groups') from t;

-- Four people are not enough, and people on a break are skipped.
update t set slot = pg_temp.slot('7 days');
update profiles set on_break = true where id = pg_temp.uid(8);
update profiles set paused_until = now() + interval '20 days' where id = pg_temp.uid(9);
select pg_temp.pick((select slot from t), 8, 9, 10, 11, 12, 13);
select is(private.run_matching(slot), 0) from t;

-- Women-only groups are made only of women who asked for one.
select pg_temp.person(n, '{fr}', 'udem', '{}', true) from generate_series(18, 22) n;
update t set slot = pg_temp.slot('8 days');
select pg_temp.pick((select slot from t), 10, 11, 12, 13, 14, 18, 19, 20, 21, 22);
select is(private.run_matching(slot), 2) from t;
select is((select count(*) from meetups m join meetup_members mm on mm.meetup_id = m.id
  join private_preferences p using (profile_id) join t on t.slot = m.slot_id where m.women_only <> p.women_only), 0::bigint);

-- Three yes answers bring a group back together a week later.
create temp table prev as select slot from t;
update meetups set status = 'completed', place_id = (select id from places limit 1)
where slot_id = (select slot from prev) and not women_only;
insert into meet_again (meetup_id, profile_id, answer)
select mm.meetup_id, mm.profile_id, mm.profile_id in (pg_temp.uid(10), pg_temp.uid(11), pg_temp.uid(12))
from meetup_members mm join meetups m on m.id = mm.meetup_id where m.status = 'completed';
update t set slot = pg_temp.slot('15 days');
select pg_temp.pick((select slot from t), 15, 16, 17);
select is(private.run_matching(slot), 1) from t;
select is((select count(*) from meetups m join t on t.slot = m.slot_id join meetup_members mm on mm.meetup_id = m.id
  where m.previous_meetup_id is not null
    and mm.profile_id in (pg_temp.uid(10), pg_temp.uid(11), pg_temp.uid(12))), 3::bigint);

select * from finish();
rollback;
