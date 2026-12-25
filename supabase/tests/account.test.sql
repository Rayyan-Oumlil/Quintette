begin;
\ir helpers.psql
select no_plan();

-- Signing up.
insert into auth.users (id, aud, role, email, email_confirmed_at)
values (pg_temp.uid(1), 'authenticated', 'authenticated', 'zelda.unique@umontreal.ca', now());
select pg_temp.act_as(1);
select is(get_me(), null, 'no profile yet');
select throws_ok($$ select get_week() $$, 'no_profile');
select throws_ok($$ select save_profile('Zeldaunique', '{fr}', '{}', 'fr', false, '{age_18,student,terms}', 'v1') $$, 'consent_missing');
select throws_ok($$ select save_profile('x@y.ca', '{fr}', '{}', 'fr', false, '{age_18,student,terms,matching}', 'v1') $$, 'bad_first_name');
select throws_ok($$ select save_profile('Zeldaunique', '{fr}', '{}', 'fr', true, '{age_18,student,terms,matching}', 'v1') $$, 'consent_missing');
select lives_ok($$ select save_profile('  Zeldaunique ', '{fr}', '{coffee}', 'fr', true, '{age_18,student,terms,matching,women_only}', 'v1') $$);
select is(get_me() ->> 'first_name', 'Zeldaunique');
select is(get_me() -> 'city' ->> 'open', 'true');
select lives_ok($$ select save_profile('Zeldaunique', '{fr,en}', '{}', 'en', false, '{}', 'v1') $$, 'editing needs no new consent');
select pg_temp.act_as_owner();
select is((select count(*) from consents where withdrawn_at is not null), 1::bigint, 'turning off women-only withdraws its consent');
update auth.users set email_confirmed_at = null;
select pg_temp.act_as(1);
select throws_ok($$ select save_profile('Zeldaunique', '{fr}', '{}', 'fr', false, '{}', 'v1') $$, 'P0001', 'unknown_domain', 'an unverified email is refused');

-- Fill every table that can hold the person, then delete the account.
select pg_temp.act_as_owner();
update auth.users set email_confirmed_at = now();
select pg_temp.person(n) from generate_series(2, 6) n;
create temp table t as select pg_temp.slot('-3 hours') as slot;
insert into availabilities (profile_id, slot_id) select pg_temp.uid(1), slot from t;
insert into meetups (slot_id, place_id, language, women_only, activity, status)
select slot, (select id from places limit 1), 'fr', false, 'coffee', 'completed' from t;
insert into meetup_members (meetup_id, profile_id, status) select m.id, pg_temp.uid(n), 'confirmed' from meetups m, generate_series(1, 5) n;
create temp table g as select id from meetups;
grant select on g to authenticated;
select pg_temp.act_as(1);
select send_message(gen_random_uuid(), id, 'Bonjour') from g;
select send_message(gen_random_uuid(), id, 'salope') from g;
select save_feedback(id, array[pg_temp.uid(2)], array[pg_temp.uid(2)], true, 'Merci') from g;
select send_report(gen_random_uuid(), pg_temp.uid(3), id, null, 'other', 'Quelque chose', true) from g;
select is(jsonb_array_length(export_my_data() -> 'messages'), 2, 'the export has every message');
select ok(export_my_data() ?& array['email', 'profile', 'consents', 'choices', 'see_again', 'reports'], 'and every part');
select pg_temp.act_as(2);
select save_feedback(id, array[pg_temp.uid(1)], array[pg_temp.uid(1)], false, '') from g;
select send_report(gen_random_uuid(), pg_temp.uid(1), id, null, 'other', '', true) from g;

-- And a seat in a coming group, which must reopen.
select pg_temp.act_as_owner();
insert into meetups (slot_id, place_id, language, women_only, activity, status)
select pg_temp.slot(), (select id from places limit 1), 'fr', false, 'walk', 'confirmed';
insert into meetup_members (meetup_id, profile_id, status)
select m.id, pg_temp.uid(n), case when n = 6 then 'standby' else 'confirmed' end
from meetups m, unnest(array[1, 2, 4, 5, 6]) n where activity = 'walk';
insert into signup_requests (email, university, kind) values ('zelda.unique@umontreal.ca', 'UdeM', 'no_email_yet');

select pg_temp.act_as(1);
select lives_ok($$ select delete_my_account() $$);
select pg_temp.act_as_owner();
create function pg_temp.traces(p text) returns setof text language plpgsql as $$
declare r record; v_n bigint;
begin
  for r in select schemaname, tablename from pg_tables where schemaname in ('public', 'private', 'auth') loop
    execute format('select count(*) from %I.%I x where x::text ilike $1', r.schemaname, r.tablename) into v_n using '%' || p || '%';
    if v_n > 0 then return next r.tablename; end if;
  end loop;
end $$;
select is_empty($$ select pg_temp.traces(pg_temp.uid(1)::text) $$, 'no table still has the id');
select is_empty($$ select pg_temp.traces('unique') $$, 'nor the email or the name');
select is((select count(*) from reports), 2::bigint, 'open reports stay, without the account');
select is((select mm.status from meetup_members mm join meetups m on m.id = mm.meetup_id
  where activity = 'walk' and profile_id = pg_temp.uid(6)), 'invited', 'the free seat goes to standby');

select * from finish();
rollback;
