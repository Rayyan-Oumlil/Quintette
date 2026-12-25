-- The weekly loop: slots, matching, invitations, standby, confirmation, cleanup.
-- Nothing here can be called by the app. private.tick runs every five minutes.

-- Next week's times appear on Thursday and close on Sunday at 8 p.m., local time.
create function private.create_slots(p_now timestamptz default now()) returns void
language sql security definer set search_path = '' as $$
  insert into public.slots (city_id, starts_at, ends_at, opens_at, closes_at, invite_at, reconfirm_from, reconfirm_by)
  select c.id,
    (d.day + t.starts) at time zone c.time_zone,
    (d.day + t.ends) at time zone c.time_zone,
    (w.monday - 4 + time '00:00') at time zone c.time_zone,
    (w.monday - 1 + time '20:00') at time zone c.time_zone,
    (w.monday + time '12:00') at time zone c.time_zone,
    (d.day - 1 + time '00:00') at time zone c.time_zone,
    (d.day - 1 + time '20:00') at time zone c.time_zone
  from public.cities c
  join public.slot_templates t on t.city_id = c.id
  cross join lateral (
    select date_trunc('week', p_now at time zone c.time_zone)::date + 7 as monday) w
  cross join lateral (select w.monday + t.isodow - 1 as day) d
  where c.status = 'open'
    and p_now >= (w.monday - 4 + time '00:00') at time zone c.time_zone
  on conflict (city_id, starts_at) do nothing;
$$;

-- Adds the best compatible person until the group reaches the target size.
create function private.grow_group(p_group uuid[], p_lang text, p_women boolean, p_target int) returns uuid[]
language plpgsql set search_path = '' as $$
declare v_next uuid;
begin
  while cardinality(p_group) < p_target loop
    select c.id into v_next
    from pg_temp.pool c
    where not c.used and c.women_only = p_women and p_lang = any (c.languages)
      and c.id <> all (p_group)
      and not exists (select 1 from pg_temp.pairs x where x.a = c.id and x.b = any (p_group) and x.blocked)
    order by (select sum(x.score) from pg_temp.pairs x where x.a = c.id and x.b = any (p_group)) desc,
      c.priority desc, c.picked_at, c.id
    limit 1;
    exit when v_next is null;
    p_group := p_group || v_next;
  end loop;
  return p_group;
end $$;

-- Groups of 5 or 6. Every group shares a language and a group preference, and
-- has no blocked pair. The result waits for a human. Returns the group count.
-- The temporary tables stay for the session, so "already exists" notices are expected.
create function private.run_matching(p_slot uuid) returns int
language plpgsql security definer set search_path = '' set client_min_messages = warning as $$
declare
  c_min constant int := 5;
  c_max constant int := 6;
  v_slot public.slots;
  v_tz text;
  v_langs text[];
  v_variant int;
  v_best int;
  v_no int;
  v_seed record;
  v_prev record;
  v_lang text;
  v_group uuid[];
  v_try uuid[];
  v_pick text;
  v_id uuid;
  v_reach int;
  v_count int := 0;
  v_row record;
  v_meetup uuid;
begin
  select * into strict v_slot from public.slots where id = p_slot for update;
  if v_slot.matched_at is not null then return 0; end if;
  select time_zone into v_tz from public.cities where id = v_slot.city_id;

  create temp table if not exists comeback (meetup_id uuid, language text, women_only boolean, profile_id uuid) on commit drop;
  create temp table if not exists pool (
    id uuid, languages text[], interests text[], university_id text, priority int, women_only boolean,
    picked_at timestamptz, used boolean, tried boolean, partners int) on commit drop;
  create temp table if not exists pairs (a uuid, b uuid, blocked boolean, score int, fits boolean, primary key (a, b)) on commit drop;
  create temp table if not exists plan (
    variant int, no int, language text, women_only boolean, previous uuid, members uuid[]) on commit drop;
  truncate pg_temp.comeback, pg_temp.pool, pg_temp.pairs, pg_temp.plan;

  -- People from last week's meetup at the same time who want the same group again.
  insert into pg_temp.comeback
  select m.id as meetup_id, m.language, m.women_only, ma.profile_id
  from public.meetups m
  join public.slots s on s.id = m.slot_id
  join public.meet_again ma on ma.meetup_id = m.id and ma.answer
  where m.status = 'completed' and s.city_id = v_slot.city_id
    and (s.starts_at at time zone v_tz) + interval '7 days' = v_slot.starts_at at time zone v_tz;

  insert into public.availabilities (profile_id, slot_id)
  select r.profile_id, p_slot from pg_temp.comeback r
  on conflict do nothing;

  insert into pg_temp.pool
  select p.id, p.languages, p.interests, p.university_id, p.priority,
    coalesce(pp.women_only, false) as women_only, a.created_at as picked_at,
    false as used, false as tried, 0 as partners
  from public.availabilities a
  join public.profiles p on p.id = a.profile_id
  left join public.private_preferences pp on pp.profile_id = p.id
  where a.slot_id = p_slot and a.status = 'open'
    and not p.on_break and (p.paused_until is null or p.paused_until < v_slot.starts_at);

  insert into pg_temp.pairs
  select a.id as a, b.id as b, bl.hit as blocked,
    case when fb.mutual then 5 else 0 end
      + least(2, (select count(*) from unnest(a.interests) i where i = any (b.interests)))
      + case when a.university_id <> b.university_id then 1 else 0 end as score,
    a.women_only = b.women_only and a.languages && b.languages and not bl.hit as fits
  from pg_temp.pool a
  join pg_temp.pool b on a.id <> b.id
  cross join lateral (select exists (
    select 1 from public.blocks x
    where (x.from_profile, x.to_profile) in ((a.id, b.id), (b.id, a.id))) as hit) bl
  cross join lateral (select
    exists (select 1 from public.feedback f where f.from_profile = a.id and f.to_profile = b.id and f.see_again)
    and exists (select 1 from public.feedback f where f.from_profile = b.id and f.to_profile = a.id and f.see_again)
      as mutual) fb;

  update pg_temp.pool p set partners = (select count(*) from pg_temp.pairs x where x.a = p.id and x.fits);

  -- One plan per preferred language, plus one without. The plan that places the most people wins.
  select array_agg(distinct l order by l) into v_langs from pg_temp.pool, unnest(languages) l;
  for v_variant in 0 .. coalesce(cardinality(v_langs), 0) loop
    update pg_temp.pool set used = false, tried = false;
    v_no := 0;

    for v_prev in
      select meetup_id, language, women_only from pg_temp.comeback
      group by 1, 2, 3 having count(*) >= 3 order by count(*) desc, meetup_id
    loop
      v_group := '{}';
      for v_id in
        select c.id from pg_temp.pool c join pg_temp.comeback r on r.profile_id = c.id
        where r.meetup_id = v_prev.meetup_id and not c.used
          and c.women_only = v_prev.women_only and v_prev.language = any (c.languages)
        order by c.priority desc, c.id
      loop
        if not exists (select 1 from pg_temp.pairs x where x.a = v_id and x.b = any (v_group) and x.blocked) then
          v_group := v_group || v_id;
        end if;
      end loop;
      if cardinality(v_group) >= 3 then
        v_group := private.grow_group(v_group, v_prev.language, v_prev.women_only, c_max);
        if cardinality(v_group) >= c_min then
          v_no := v_no + 1;
          insert into pg_temp.plan values
            (v_variant, v_no, v_prev.language, v_prev.women_only, v_prev.meetup_id, v_group);
          update pg_temp.pool set used = true where id = any (v_group);
        end if;
      end if;
    end loop;

    loop
      -- The hardest person to place goes first.
      select * into v_seed from pg_temp.pool
      where not used and not tried order by partners, priority desc, picked_at, id limit 1;
      exit when not found;

      v_group := '{}';
      v_pick := null;
      for v_lang in
        select l from unnest(v_seed.languages) l
        order by l is not distinct from (case when v_variant > 0 then v_langs[v_variant] end) desc, l
      loop
        select count(*) into v_reach from pg_temp.pool c
        where not c.used and c.women_only = v_seed.women_only and v_lang = any (c.languages);
        continue when v_reach < c_min;
        -- Ten people make two groups of five, not one of six and four left out.
        v_try := private.grow_group(array[v_seed.id], v_lang, v_seed.women_only,
          least(c_max, ceil(v_reach::numeric / (v_reach / c_min))::int));
        if cardinality(v_try) >= c_min and v_pick is null then
          v_group := v_try;
          v_pick := v_lang;
        end if;
      end loop;

      if v_pick is null then
        update pg_temp.pool set tried = true where id = v_seed.id;
      else
        v_no := v_no + 1;
        insert into pg_temp.plan values (v_variant, v_no, v_pick, v_seed.women_only, null, v_group);
        update pg_temp.pool set used = true where id = any (v_group);
      end if;
    end loop;
  end loop;

  select variant into v_best from (
    select variant, sum(cardinality(members)) as placed,
      sum((select sum(x.score) from pg_temp.pairs x where x.a = any (members) and x.b = any (members))) as score
    from pg_temp.plan group by variant) t
  order by placed desc, score desc, variant limit 1;

  for v_row in select * from pg_temp.plan where variant = v_best order by no loop
    insert into public.meetups (slot_id, language, women_only, activity, previous_meetup_id)
    select p_slot, v_row.language, v_row.women_only,
      coalesce((
        select act from public.availabilities a, unnest(a.activities) act
        where a.slot_id = p_slot and a.profile_id = any (v_row.members)
        group by act order by count(*) desc, act limit 1), 'coffee'),
      v_row.previous
    returning id into v_meetup;
    -- Suggest a checked place that fits, preferring one no other group uses then.
    update public.meetups m set place_id = (
      select pl.id from public.places pl
      where pl.city_id = v_slot.city_id and pl.active and pl.checked_at is not null
        and m.activity = any (pl.activities)
      order by (select count(*) from public.meetups o where o.slot_id = p_slot and o.place_id = pl.id), pl.name
      limit 1)
    where m.id = v_meetup;
    insert into public.meetup_members (meetup_id, profile_id, status)
    select v_meetup, unnest(v_row.members), 'invited';
    update public.availabilities set status = 'matched'
    where slot_id = p_slot and profile_id = any (v_row.members);
    v_count := v_count + 1;
  end loop;

  -- Everyone else waits for a seat in a group they fit, or hears that there is none.
  for v_row in
    select c.* from pg_temp.pool c
    join public.availabilities a on a.profile_id = c.id and a.slot_id = p_slot and a.status = 'open'
    order by c.priority desc, c.picked_at, c.id
  loop
    select m.id into v_meetup from public.meetups m
    where m.slot_id = p_slot and m.women_only = v_row.women_only and m.language = any (v_row.languages)
      and not exists (
        select 1 from public.meetup_members mm
        join pg_temp.pairs x on x.a = v_row.id and x.b = mm.profile_id and x.blocked
        where mm.meetup_id = m.id)
    order by (select count(*) from public.meetup_members mm where mm.meetup_id = m.id), m.id
    limit 1;
    if v_meetup is not null then
      insert into public.meetup_members (meetup_id, profile_id, status) values (v_meetup, v_row.id, 'standby');
    end if;
    update public.availabilities set status = case when v_meetup is null then 'unmatched' else 'standby' end
    where slot_id = p_slot and profile_id = v_row.id;
    update public.profiles set priority = priority + 1 where id = v_row.id;
  end loop;

  -- People on a break do not wait for an answer.
  update public.availabilities set status = 'unmatched' where slot_id = p_slot and status = 'open';
  update public.slots set matched_at = now() where id = p_slot;
  return v_count;
end $$;

-- A group that was never announced disappears, and its people simply have no
-- group this week. An announced group stays, so everyone sees it was cancelled.
create function private.cancel_meetup(p_meetup uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.profiles p set priority = priority + 1
  from public.meetup_members mm
  where mm.meetup_id = p_meetup and mm.profile_id = p.id and mm.status in ('invited', 'confirmed');
  update public.availabilities a set status = 'unmatched'
  from public.meetup_members mm join public.meetups m on m.id = mm.meetup_id
  where m.id = p_meetup and m.status in ('proposed', 'approved')
    and a.slot_id = m.slot_id and a.profile_id = mm.profile_id;
  delete from public.meetups where id = p_meetup and status in ('proposed', 'approved');
  update public.meetups set status = 'cancelled' where id = p_meetup;
end $$;

-- Brings a group up to date after any change of seats: opens it at four
-- confirmed people, offers free seats to standby, or cancels it.
create function private.settle_meetup(p_meetup uuid, p_now timestamptz default now()) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_m public.meetups;
  v_s public.slots;
  v_active int;
  v_confirmed int;
begin
  select * into v_m from public.meetups where id = p_meetup for update;
  if v_m.status not in ('inviting', 'confirmed') then return; end if;
  select * into v_s from public.slots where id = v_m.slot_id;
  if p_now >= v_s.starts_at then return; end if;

  -- No new invitation in the last two hours.
  if p_now < v_s.starts_at - interval '2 hours' then
    select count(*) into v_active from public.meetup_members
    where meetup_id = p_meetup and status in ('invited', 'confirmed');
    update public.meetup_members mm
    set status = 'invited',
        respond_by = least(p_now + interval '24 hours',
          case when p_now < v_s.reconfirm_by then v_s.reconfirm_by else v_s.starts_at - interval '2 hours' end)
    where mm.meetup_id = p_meetup and mm.profile_id in (
      select w.profile_id from public.meetup_members w
      join public.profiles p on p.id = w.profile_id
      where w.meetup_id = p_meetup and w.status = 'standby'
        and not p.on_break and (p.paused_until is null or p.paused_until < v_s.starts_at)
        and not exists (
          select 1 from public.meetup_members o
          where o.meetup_id = p_meetup and o.status in ('invited', 'confirmed')
            and private.is_blocked(o.profile_id, w.profile_id))
      order by p.priority desc, w.created_at, w.profile_id
      limit greatest(0, 6 - v_active));
  end if;

  select count(*) filter (where status in ('invited', 'confirmed')),
         count(*) filter (where status = 'confirmed')
  into v_active, v_confirmed
  from public.meetup_members where meetup_id = p_meetup;

  if v_active < 4 then
    perform private.cancel_meetup(p_meetup);
  elsif v_confirmed >= 4 then
    update public.meetups set status = 'confirmed' where id = p_meetup;
  end if;
end $$;

-- Seats count as attended or missed only when two members agree.
create function private.count_attendance(p_meetup uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.meetup_members mm
  set status = case when v.came >= 2 then 'attended' else 'no_show' end
  from (
    select about_profile, count(*) filter (where came) as came, count(*) filter (where not came) as missed
    from public.attendance_votes where meetup_id = p_meetup group by about_profile) v
  where mm.meetup_id = p_meetup and mm.profile_id = v.about_profile and mm.status = 'confirmed'
    and mm.contested_at is null
    and (v.came >= 2 or (v.missed >= 2 and v.came = 0));

  -- Every second no-show pauses matching for four weeks.
  update public.profiles p set paused_until = now() + interval '28 days'
  from public.meetup_members mm
  where mm.meetup_id = p_meetup and mm.profile_id = p.id and mm.status = 'no_show'
    and (select count(*) from public.meetup_members a where a.profile_id = p.id and a.status = 'no_show') % 2 = 0;

  update public.meetups set attendance_counted_at = now() where id = p_meetup;
end $$;

create function private.tick(p_now timestamptz default now()) returns void
language plpgsql security definer set search_path = '' as $$
declare r record;
begin
  perform private.create_slots(p_now);

  for r in select id from public.slots where matched_at is null and closes_at <= p_now order by starts_at loop
    if (select starts_at from public.slots where id = r.id) > p_now then
      perform private.run_matching(r.id);
    else
      update public.slots set matched_at = p_now where id = r.id;
    end if;
  end loop;

  -- Invitations go out on Monday at noon, or as soon as a late group is approved.
  for r in
    select m.id, s.reconfirm_by from public.meetups m join public.slots s on s.id = m.slot_id
    where m.status = 'approved' and s.invite_at <= p_now
  loop
    if p_now >= r.reconfirm_by then
      perform private.cancel_meetup(r.id);
    else
      update public.meetups set status = 'inviting' where id = r.id;
      update public.meetup_members set respond_by = least(p_now + interval '24 hours', r.reconfirm_by)
      where meetup_id = r.id and status = 'invited';
    end if;
  end loop;

  -- Nobody approved the group in time.
  for r in
    select m.id from public.meetups m join public.slots s on s.id = m.slot_id
    where m.status = 'proposed' and s.reconfirm_by <= p_now
  loop
    perform private.cancel_meetup(r.id);
  end loop;

  for r in
    select m.id, s.reconfirm_by, s.starts_at from public.meetups m join public.slots s on s.id = m.slot_id
    where m.status in ('inviting', 'confirmed') and s.ends_at > p_now
  loop
    update public.meetup_members set status = 'expired'
    where meetup_id = r.id and (
      (status = 'invited' and respond_by <= p_now)
      or (status = 'confirmed' and reconfirmed_at is null and r.reconfirm_by <= p_now));
    perform private.settle_meetup(r.id, p_now);
  end loop;

  -- A group that never reached four confirmed people does not run.
  for r in
    select m.id from public.meetups m join public.slots s on s.id = m.slot_id
    where m.status = 'inviting' and s.starts_at <= p_now
  loop
    perform private.cancel_meetup(r.id);
  end loop;

  update public.meetups m set status = 'completed'
  from public.slots s where s.id = m.slot_id and m.status = 'confirmed' and s.ends_at <= p_now;

  for r in
    select m.id from public.meetups m join public.slots s on s.id = m.slot_id
    where m.status = 'completed' and m.attendance_counted_at is null and s.ends_at + interval '3 days' <= p_now
  loop
    perform private.count_attendance(r.id);
  end loop;

  -- Data is kept only as long as the privacy section of the spec says.
  delete from public.messages x using public.meetups m, public.slots s
  where x.meetup_id = m.id and s.id = m.slot_id and s.ends_at + interval '30 days' <= p_now;
  delete from public.availabilities a using public.slots s
  where s.id = a.slot_id and s.ends_at + interval '60 days' <= p_now;
  delete from public.feedback where created_at + interval '12 months' <= p_now;
  delete from public.meet_again where created_at + interval '12 months' <= p_now;
  delete from public.attendance_votes v using public.meetups m, public.slots s
  where v.meetup_id = m.id and s.id = m.slot_id and s.ends_at + interval '12 months' <= p_now;
end $$;

create extension if not exists pg_cron;
select cron.schedule('campus-tick', '*/5 * * * *', 'select private.tick()');
