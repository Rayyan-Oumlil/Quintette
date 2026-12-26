begin;
\ir helpers.psql
select no_plan();

select pg_temp.person(1, uni => 'sherbrooke');
select pg_temp.person(2);
create temp table t as select pg_temp.slot() as slot;
grant select on t to authenticated;

select pg_temp.act_as(1);
select is(get_me() -> 'city' ->> 'id', 'sherbrooke', 'a person starts in the city of their university');
select is(jsonb_array_length(get_week()), 0, 'and sees only its times');
select is(get_cities() -> 0 ->> 'id', 'montreal', 'open cities come first');
select throws_ok($$ select set_city('atlantis') $$, 'bad_city');

select lives_ok($$ select set_city('montreal') $$);
select is(get_me() -> 'city' ->> 'name', 'Montréal');
select is(get_me() -> 'city' ->> 'waiting', '2', 'the count follows the person');
select is(get_me() ->> 'university', 'Sherbrooke', 'the university stays');
select is(jsonb_array_length(get_week()), 1);
select lives_ok($$ select save_choices(array(select slot from t), '{coffee}') $$, 'they can choose a time there');
select lives_ok($$ select save_profile('Testa', '{fr}', '{}', 'fr', false, '{}', 'v1') $$);
select is(get_me() -> 'city' ->> 'id', 'montreal', 'editing the profile keeps the city');
select is(export_my_data() -> 'profile' ->> 'city_id', 'montreal', 'the city is in the export');

select set_city('sherbrooke');
select pg_temp.act_as_owner();
select is((select count(*) from availabilities), 0::bigint, 'moving drops the times chosen in the old city');
select pg_temp.act_as(1);
select throws_ok($$ select save_choices(array(select slot from t), '{coffee}') $$, 'slot_closed');

-- From the moment a chosen time closes until the meetup is over.
select set_city('montreal');
select save_choices(array(select slot from t), '{coffee}');
select pg_temp.act_as_owner();
select pg_temp.advance(slot, '2 days') from t;
select pg_temp.act_as(1);
select throws_ok($$ select set_city('sherbrooke') $$, 'city_busy');
select lives_ok($$ select set_city('montreal') $$, 'staying is always fine');
select pg_temp.act_as_owner();
select pg_temp.advance(slot, '4 days') from t;
select pg_temp.act_as(1);
select lives_ok($$ select set_city('sherbrooke') $$, 'free to move again afterwards');
select pg_temp.act_as_owner();
select is((select count(*) from availabilities), 1::bigint, 'past choices stay');

-- Matching adds people who want the same group again, but not someone who moved.
delete from availabilities;
insert into availabilities (profile_id, slot_id) select pg_temp.uid(n), slot from t, generate_series(1, 2) n;
select results_eq($$ select profile_id from availabilities $$, $$ values (pg_temp.uid(2)) $$, 'no time in another city');

select * from finish();
rollback;
