-- A person starts in the city of their university and can move to another one:
-- a campus elsewhere, an online university, or a term away.

alter table public.profiles add column city_id text references public.cities;
update public.profiles p set city_id = u.city_id
from public.universities u where u.id = p.university_id;
alter table public.profiles alter column city_id set not null;

create function private.start_in_university_city() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.city_id := (select city_id from public.universities where id = new.university_id);
  return new;
end $$;
create trigger start_in_university_city before insert on public.profiles
  for each row when (new.city_id is null) execute function private.start_in_university_city();

create function public.get_cities() returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_agg(jsonb_build_object('id', id, 'name', name, 'open', status = 'open')
    order by status = 'open' desc, name)
  from public.cities;
$$;

-- Once a chosen time has closed, groups are being formed or are about to meet, so
-- the person stays until it is over. The rule looks only at the person's own choices:
-- the answer must not hint at a match that is still secret.
create function public.set_city(p_city text) returns void
language plpgsql security definer set search_path = '' as $$
declare v_me uuid := private.me();
begin
  if not exists (select 1 from public.cities where id = p_city) then perform private.fail('bad_city'); end if;
  if p_city = (select city_id from public.profiles where id = v_me) then return; end if;
  if exists (
    select 1 from public.availabilities a join public.slots s on s.id = a.slot_id
    where a.profile_id = v_me and s.ends_at > now() and (s.closes_at <= now() or s.matched_at is not null)) then
    perform private.fail('city_busy');
  end if;

  delete from public.availabilities a using public.slots s
  where a.profile_id = v_me and s.id = a.slot_id and s.ends_at > now();
  update public.profiles set city_id = p_city where id = v_me;
end $$;

-- Matching adds people who want last week's group again. Not someone who moved away.
create function private.only_own_city() returns trigger
language plpgsql set search_path = '' as $$
begin
  if (select city_id from public.slots where id = new.slot_id)
    is distinct from (select city_id from public.profiles where id = new.profile_id) then
    return null;
  end if;
  return new;
end $$;
create trigger only_own_city before insert on public.availabilities
  for each row execute function private.only_own_city();

-- The functions below are as before, with the person's city instead of the university's.

create or replace function public.get_me() returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'id', p.id,
    'first_name', p.first_name,
    'languages', p.languages,
    'interests', p.interests,
    'locale', p.locale,
    'women_only', coalesce(pp.women_only, false),
    'on_break', p.on_break,
    'email_reminders', p.email_reminders,
    'suspended', p.suspended_at is not null,
    'paused_until', case when p.paused_until > now() then p.paused_until end,
    'university', u.short_name,
    'city', jsonb_build_object(
      'id', c.id, 'name', c.name, 'open', c.status = 'open', 'needed', c.opens_at_count,
      'waiting', (select count(*) from public.profiles x where x.city_id = c.id)))
  from public.profiles p
  join public.universities u on u.id = p.university_id
  join public.cities c on c.id = p.city_id
  left join public.private_preferences pp on pp.profile_id = p.id
  where p.id = auth.uid();
$$;

create or replace function public.get_week() returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', s.id, 'starts_at', s.starts_at, 'ends_at', s.ends_at, 'closes_at', s.closes_at,
    'offset_min', private.city_offset(s.city_id, s.starts_at),
    'open', now() < s.closes_at,
    -- A match stays a secret until its invitation goes out.
    'status', case
      when a.status is null then null
      when now() < s.invite_at then 'open'
      when g.seat = 'standby' and g.status <> 'cancelled' then 'standby'
      when g.seat in ('invited', 'confirmed') and g.status <> 'cancelled' then 'matched'
      when g.seat is not null or a.status = 'unmatched' then 'unmatched'
      else 'open' end,
    'activities', coalesce(a.activities, '{}')) order by s.starts_at), '[]')
  from public.slots s
  join public.profiles p on p.city_id = s.city_id and p.id = private.me()
  left join public.availabilities a on a.slot_id = s.id and a.profile_id = p.id
  left join lateral (
    select mm.status as seat, m.status
    from public.meetup_members mm join public.meetups m on m.id = mm.meetup_id
    where m.slot_id = s.id and mm.profile_id = p.id
      and m.status in ('inviting', 'confirmed', 'cancelled')) g on true
  where s.opens_at <= now() and s.starts_at > now();
$$;

create or replace function public.save_choices(p_slots uuid[], p_activities text[]) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_me uuid := private.me();
  v_open uuid[];
begin
  select coalesce(array_agg(s.id), '{}') into v_open
  from public.slots s
  join public.profiles p on p.city_id = s.city_id
  where p.id = v_me and s.opens_at <= now() and s.closes_at > now() and s.matched_at is null;

  if not p_slots <@ v_open then perform private.fail('slot_closed'); end if;
  if cardinality(p_slots) > 0 and exists (
    select 1 from public.profiles where id = v_me and (on_break or paused_until > now())) then
    perform private.fail('paused');
  end if;

  delete from public.availabilities
  where profile_id = v_me and slot_id = any (v_open) and slot_id <> all (p_slots);
  insert into public.availabilities (profile_id, slot_id, activities)
  select v_me, unnest(p_slots), p_activities
  on conflict (profile_id, slot_id) do update set activities = excluded.activities;
end $$;

create or replace function public.claim_emails(p_limit int) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v jsonb;
begin
  with due as materialized (
    select * from private.unsent_emails()
    order by array_position(array['report', 'report_late', 'cancelled'], kind), deadline limit p_limit
  ), claimed as (
    insert into private.emails as e (kind, user_id, ref, next_try_at)
    select kind, user_id, ref, now() + interval '2 minutes' from due
    on conflict (kind, user_id, ref) do update
    set tries = e.tries + 1, next_try_at = now() + least(60, 2 ^ least(e.tries + 1, 6)) * interval '1 minute'
    where e.sent_at is null and e.next_try_at <= now()
    returning e.id, e.kind, e.user_id, e.ref
  )
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', c.id, 'kind', c.kind, 'to', u.email, 'locale', coalesce(p.locale, 'fr'),
    'time_zone', coalesce(ci.time_zone, 'America/Toronto'),
    'starts_at', d.starts_at, 'deadline', d.deadline, 'amount', d.amount, 'urgent', d.urgent)), '[]')
  into v
  from claimed c
  join due d using (kind, user_id, ref)
  join auth.users u on u.id = c.user_id
  left join public.profiles p on p.id = c.user_id
  left join public.cities ci on ci.id = p.city_id;
  return v;
end $$;

revoke execute on function private.start_in_university_city, private.only_own_city from public, anon, authenticated;
revoke execute on function public.get_cities, public.set_city from public, anon;
grant execute on function public.get_cities, public.set_city to authenticated;
