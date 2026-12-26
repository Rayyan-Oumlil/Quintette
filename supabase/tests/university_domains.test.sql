begin;
\ir helpers.psql
select no_plan();

select is(private.university_for(email), university, email) from (values
  ('a@umontreal.ca', 'udem'),
  ('A@Mail.McGill.ca', 'mcgill'),
  ('a@live.concordia.ca', 'concordia'),
  ('a@mail.concordia.ca', 'concordia'),
  ('a@courrier.uqam.ca', 'uqam'),
  ('a@ens.etsmtl.ca', 'ets'),
  ('a@univ.teluq.ca', 'teluq'),
  ('a@my.yorku.ca', 'york'),
  ('a@yorku.ca', 'york'),
  ('a@ontariotechu.net', 'ontariotech'),
  -- Staff, where students have their own domain.
  ('a@mcgill.ca', null),
  ('a@concordia.ca', null),
  ('a@uqam.ca', null),
  ('a@etsmtl.ca', null),
  ('a@ubc.ca', null),
  -- Alumni addresses.
  ('a@alum.utoronto.ca', null),
  ('a@alumni.ubc.ca', null),
  ('a@alumni.trentu.ca', null),
  -- One mailbox, one account.
  ('a+b@umontreal.ca', null)
) t (email, university);

select is_empty($$ select d from universities, unnest(email_domains) d where d !~ '^[a-z0-9-]+(\.[a-z0-9-]+)+$' $$,
  'domains are plain lower case');
select is_empty($$
  select a.id, b.id from universities a, unnest(a.email_domains) x, universities b, unnest(b.email_domains) y
  where a.id <> b.id and (x = y or x like '%.' || y) $$, 'no address can belong to two universities');
select results_eq($$ select id from cities where status = 'open' $$, $$ values ('montreal') $$, 'only Montréal is open');

select * from finish();
rollback;
