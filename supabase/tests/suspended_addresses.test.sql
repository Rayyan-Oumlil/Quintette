begin;
\ir helpers.psql
select no_plan();
delete from private.suspended_addresses;

create function pg_temp.back(n int) returns void language sql as $$
  insert into auth.users (id, aud, role, email, email_confirmed_at)
  values (pg_temp.uid(n + 10), 'authenticated', 'authenticated', 'test' || n || '@umontreal.ca', now());
$$;
create function pg_temp.join_as(n int) returns void language sql as $$
  select public.save_profile('Test', '{fr}', '{}', 'fr', false, '{age_18,student,terms,matching}', 't');
$$;
grant execute on all functions in schema pg_temp to authenticated;

-- 1 is suspended, 2 is not.
select pg_temp.person(n) from generate_series(1, 2) n;
update profiles set suspended_at = now() - interval '20 days' where id = pg_temp.uid(1);
select pg_temp.act_as(1);
select delete_my_account();
select pg_temp.act_as(2);
select delete_my_account();
select pg_temp.act_as_owner();

select is((select count(*) from auth.users), 0::bigint, 'both accounts are gone');
select is((select count(*) from private.suspended_addresses), 1::bigint, 'only the suspension stays');
select ok(scrambled !~ 'test1' and scrambled ~ '^[0-9a-f]{64}$', 'without the address') from private.suspended_addresses;

select pg_temp.back(n) from generate_series(1, 2) n;
select ok(is_university_email('test1@umontreal.ca'), 'the sign-up screen says nothing about it');
select pg_temp.act_as(11);
select pg_temp.join_as(1);
select ok((get_me() ->> 'suspended')::boolean, 'the same person is still suspended');
select pg_temp.act_as(12);
select pg_temp.join_as(2);
select ok(not (get_me() ->> 'suspended')::boolean, 'someone else is not');
select pg_temp.act_as_owner();
select is((select suspended_at from profiles where id = pg_temp.uid(11)), now() - interval '20 days', 'since the same day');
select is((select count(*) from private.suspended_addresses), 0::bigint, 'the copy goes away while the account exists');
select is((select count(*) from private.due_emails() where kind = 'suspended'), 0::bigint, 'no second email');

-- Deleted by the team, in another letter case, and forgotten after two years.
update profiles set suspended_at = null where id = pg_temp.uid(11);
delete from auth.users where id = pg_temp.uid(11);
select is((select count(*) from private.suspended_addresses), 0::bigint, 'nothing stays once the suspension was lifted');
update profiles set suspended_at = now() where id = pg_temp.uid(12);
delete from auth.users where id = pg_temp.uid(12);
select is((select scrambled from private.suspended_addresses), private.scramble('Test2@UMontreal.ca'), 'capital letters change nothing');
select private.forget_suspended_addresses(now() + interval '23 months');
select is((select count(*) from private.suspended_addresses), 1::bigint, 'kept for 24 months');
select private.forget_suspended_addresses(now() + interval '24 months 1 day');
select is((select count(*) from private.suspended_addresses), 0::bigint, 'then deleted');

select pg_temp.act_as(12);
select throws_ok('select * from private.suspended_addresses', '42501', null, 'the app cannot read it');
select pg_temp.act_as_owner();

select * from finish();
rollback;
