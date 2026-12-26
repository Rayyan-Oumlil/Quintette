-- Saving a time and changing city at the same instant could leave the person with a
-- time in the city they left. Now one waits for the other.
create or replace function private.only_own_city() returns trigger
language plpgsql set search_path = '' as $$
declare v_city text;
begin
  select city_id into v_city from public.profiles where id = new.profile_id for share;
  if (select city_id from public.slots where id = new.slot_id) is distinct from v_city then
    return null;
  end if;
  return new;
end $$;

create or replace function public.set_city(p_city text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_me uuid := private.me();
  v_city text;
begin
  if not exists (select 1 from public.cities where id = p_city) then perform private.fail('bad_city'); end if;
  select city_id into v_city from public.profiles where id = v_me for no key update;
  if p_city = v_city then return; end if;
  if exists (
    select 1 from public.availabilities a join public.slots s on s.id = a.slot_id
    where a.profile_id = v_me and s.ends_at > now() and (s.closes_at <= now() or s.matched_at is not null)) then
    perform private.fail('city_busy');
  end if;

  delete from public.availabilities a using public.slots s
  where a.profile_id = v_me and s.id = a.slot_id and s.ends_at > now();
  update public.profiles set city_id = p_city where id = v_me;
end $$;

-- The waitlist says « puis on t'écrit », but nothing was sent when a city opened.
alter table public.cities add column opened_at timestamptz;

create function private.stamp_city_opening() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.opened_at := case when new.status = 'open' then now() end;
  return new;
end $$;
create trigger stamp_city_opening before update of status on public.cities
  for each row when (new.status is distinct from old.status) execute function private.stamp_city_opening();
revoke execute on function private.stamp_city_opening from public, anon, authenticated;

-- As before, with the email to people who were waiting for their city.
create or replace function private.due_emails(p_now timestamptz default now()) returns table (
  kind text, user_id uuid, ref text, starts_at timestamptz, deadline timestamptz, amount int, urgent boolean)
language sql stable security definer set search_path = '' as $$
  with seats as (
    select mm.*, m.status as group_status, s.starts_at, s.ends_at, s.reconfirm_from, s.reconfirm_by
    from public.meetup_members mm
    join public.meetups m on m.id = mm.meetup_id
    join public.slots s on s.id = m.slot_id
    where s.ends_at > p_now - interval '3 days'
  ), reminders as (
    select 'invited' as kind, profile_id as user_id, meetup_id::text as ref, starts_at, respond_by as deadline
    from seats where group_status in ('inviting', 'confirmed') and status = 'invited' and respond_by > p_now
    union all
    select 'answer_soon', profile_id, meetup_id::text, starts_at, respond_by
    from seats x where group_status in ('inviting', 'confirmed') and status = 'invited'
      and respond_by > p_now and respond_by - interval '4 hours' <= p_now
      and exists (select 1 from private.emails e where e.kind = 'invited' and e.user_id = x.profile_id
        and e.ref = x.meetup_id::text and e.sent_at <= p_now - interval '6 hours')
    union all
    -- reconfirm_from is midnight. The email waits for the morning.
    select 'reconfirm', profile_id, meetup_id::text, starts_at, reconfirm_by
    from seats where group_status in ('inviting', 'confirmed') and status = 'confirmed'
      and reconfirmed_at is null and p_now >= reconfirm_from + interval '8 hours' and p_now < reconfirm_by
    union all
    select 'feedback', profile_id, meetup_id::text, starts_at, null
    from seats x where group_status = 'completed' and status = 'confirmed' and contested_at is null
      and not exists (select 1 from public.meet_again a where a.meetup_id = x.meetup_id and a.profile_id = x.profile_id)
    union all
    -- One email for the week, when none of the person's times worked.
    select 'no_group', a.profile_id, extract(epoch from s.invite_at)::bigint::text, null, null
    from public.availabilities a
    join public.slots s on s.id = a.slot_id
    where s.invite_at <= p_now and s.starts_at > p_now
    group by a.profile_id, s.invite_at having bool_and(a.status = 'unmatched')
    union all
    select 'city_open', p.id, c.id || ':' || extract(epoch from c.opened_at)::bigint, null, null
    from public.cities c join public.profiles p on p.city_id = c.id
    where c.opened_at > p_now - interval '7 days' and p.created_at < c.opened_at
  ), always as (
    -- Without these a person could go to a meetup that does not exist.
    select 'cancelled' as kind, profile_id as user_id, meetup_id::text as ref, starts_at, null::timestamptz as deadline
    from seats where group_status = 'cancelled' and status in ('invited', 'confirmed')
      and starts_at > p_now - interval '1 hour'
    union all
    select 'suspended', id, extract(epoch from suspended_at)::bigint::text, null, null
    from public.profiles where suspended_at > p_now - interval '7 days'
    union all
    select 'paused', id, extract(epoch from paused_until)::bigint::text, null, paused_until
    from public.profiles where paused_until > p_now and suspended_at is null
    union all
    select 'reply', from_profile, id || ':' || md5(reply), null, null
    from public.reports where reply <> '' and from_profile is not null
      and replied_at > p_now - interval '7 days'
    union all
    -- An unused account is deleted after 12 months, and at least 30 days after this.
    select 'unused', p.id, extract(epoch from l.at)::bigint::text, null, greatest(l.at + interval '12 months', p_now + interval '30 days')
    from public.profiles p cross join lateral (select private.last_active(p.id) as at) l
    where p.created_at + interval '11 months' <= p_now and l.at + interval '11 months' <= p_now
      and not exists (select 1 from public.admins a where a.user_id = p.id)
  )
  select r.kind, r.user_id, r.ref, r.starts_at, r.deadline, null::int, null::boolean
  from reminders r join public.profiles p on p.id = r.user_id
  where p.email_reminders and p.suspended_at is null and (r.kind not in ('no_group', 'city_open') or not p.on_break)
  union all
  select a.kind, a.user_id, a.ref, a.starts_at, a.deadline, null, null from always a
  union all
  -- To the team. Nobody hears about a report that names them.
  select x.kind, a.user_id, x.id::text, null, null, null, private.is_urgent(x.reason)
  from public.admins a
  join lateral (
    select 'report' as kind, r.* from public.reports r
    union all
    select 'report_late', r.* from public.reports r
    where private.is_urgent(r.reason) and r.created_at + interval '6 hours' <= p_now
  ) x on x.first_reply_at is null and x.status <> 'closed' and x.about_profile is distinct from a.user_id
  union all
  select x.kind, a.user_id, extract(epoch from x.invite_at)::bigint::text, null, x.deadline, x.amount, null
  from public.admins a
  cross join (
    select case when s.invite_at > p_now then 'approve' else 'approve_late' end as kind, s.invite_at,
      case when s.invite_at > p_now then s.invite_at else min(s.reconfirm_by) end as deadline, count(*)::int as amount
    from public.meetups m join public.slots s on s.id = m.slot_id
    where m.status = 'proposed' and s.reconfirm_by > p_now
    group by s.invite_at) x;
$$;
