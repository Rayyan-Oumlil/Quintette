begin;
\ir helpers.psql
select no_plan();

-- 1,000 random sets of people never break a rule.
select pg_temp.person(n) from generate_series(1, 26) n;
create temp table problems (what text, seed int);
create temp table totals (groups int, returning_groups int, standby int);
insert into totals values (0, 0, 0);
do $$
declare
  v_slot uuid;
  v_size int;
begin
  perform setseed(0.42);
  for i in 1 .. 1000 loop
    update profiles p set
      languages = (array['{fr}', '{en}', '{fr,en}', '{en,es}', '{fr,ar}', '{fr,en,zh}'])[1 + floor(random() * 6)]::text[],
      university_id = (array['udem', 'mcgill', 'uqam'])[1 + floor(random() * 3)],
      interests = (array['{}', '{coffee}', '{coffee,city}', '{city,sports}'])[1 + floor(random() * 4)]::text[],
      on_break = random() < 0.05, paused_until = null, priority = floor(random() * 3);
    update private_preferences set women_only = random() < 0.35, consent_at = now();
    delete from blocks;
    insert into blocks select a.id, b.id from profiles a, profiles b where a.id <> b.id and random() < 0.03;
    v_slot := pg_temp.slot('3 days'::interval + i * interval '7 days');
    v_size := 3 + floor(random() * 24);
    insert into availabilities (profile_id, slot_id, activities)
    select id, v_slot, '{coffee}' from profiles order by random() limit v_size;
    perform private.run_matching(v_slot);

    insert into problems
    select 'size', i from meetups m join meetup_members mm on mm.meetup_id = m.id
      where m.slot_id = v_slot and mm.status = 'invited' group by m.id having count(*) not between 5 and 6
    union all select 'language', i from meetups m join meetup_members mm on mm.meetup_id = m.id
      join profiles p on p.id = mm.profile_id where m.slot_id = v_slot and m.language <> all (p.languages)
    union all select 'preference', i from meetups m join meetup_members mm on mm.meetup_id = m.id
      join private_preferences p using (profile_id) where m.slot_id = v_slot and m.women_only <> p.women_only
    union all select 'break', i from meetups m join meetup_members mm on mm.meetup_id = m.id
      join profiles p on p.id = mm.profile_id where m.slot_id = v_slot and p.on_break
    union all select 'blocked', i from meetups m join meetup_members a on a.meetup_id = m.id
      join meetup_members b on b.meetup_id = m.id join blocks x on x.from_profile = a.profile_id and x.to_profile = b.profile_id
      where m.slot_id = v_slot and (a.status = 'invited' or b.status = 'invited')
    union all select 'two seats', i from meetups m join meetup_members mm on mm.meetup_id = m.id
      where m.slot_id = v_slot group by mm.profile_id having count(*) > 1
    union all select 'no answer', i from availabilities where slot_id = v_slot and status = 'open';
    update totals set groups = groups + (select count(*) from meetups where slot_id = v_slot),
      returning_groups = returning_groups + (select count(*) from meetups where slot_id = v_slot and previous_meetup_id is not null),
      standby = standby + (select count(*) from availabilities where slot_id = v_slot and status = 'standby');

    -- Last week's groups happened, and most people want them again.
    delete from meetups where slot_id <> v_slot;
    update meetups set status = 'completed', place_id = (select id from places limit 1);
    insert into meet_again (meetup_id, profile_id, answer)
    select meetup_id, profile_id, random() < 0.7 from meetup_members where status = 'invited';
  end loop;
end $$;
select is_empty('select * from problems', 'no rule is ever broken');
select cmp_ok(groups, '>', 500, 'the random sets did make groups') from totals;
select cmp_ok(returning_groups, '>', 100, 'including returning groups') from totals;
select cmp_ok(standby, '>', 100, 'and standby seats') from totals;

select * from finish();
rollback;
