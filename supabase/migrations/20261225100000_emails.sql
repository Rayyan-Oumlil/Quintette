-- Emails to people and to the team. What is due is worked out from the data each
-- time, so an email that is no longer true is never sent. private.emails only
-- remembers what went out: no address and no text.

alter table public.profiles add column email_reminders boolean not null default true;

create table private.emails (
  id uuid not null unique default gen_random_uuid(),
  kind text not null,
  user_id uuid not null references auth.users on delete cascade,
  -- What the email is about, so that it goes out once.
  ref text not null,
  tries int not null default 1,
  next_try_at timestamptz not null,
  sent_at timestamptz,
  created_at timestamptz not null default now(),
  primary key (kind, user_id, ref)
);
create index on private.emails (user_id);
alter table private.emails enable row level security;
revoke all on private.emails from anon, authenticated;

create function private.is_urgent(p_reason text) returns boolean
language sql immutable set search_path = '' as $$
  select p_reason in ('threat', 'harassment', 'unsafe', 'under_18');
$$;

-- The last time a person used the app. An open app renews its session every hour.
create function private.last_active(p_user uuid) returns timestamptz
language sql stable security definer set search_path = '' as $$
  select greatest(u.created_at, u.last_sign_in_at,
    (select max(greatest(s.created_at, s.refreshed_at at time zone 'UTC')) from auth.sessions s where s.user_id = u.id),
    (select max(a.created_at) from public.availabilities a where a.profile_id = u.id),
    (select max(x.created_at) from public.meet_again x where x.profile_id = u.id))
  from auth.users u where u.id = p_user;
$$;

-- Every email that is true right now, sent or not.
create function private.due_emails(p_now timestamptz default now()) returns table (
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
      and coalesce(closed_at, first_reply_at) > p_now - interval '7 days'
    union all
    -- An unused account is deleted after 12 months, and at least 30 days after this.
    select 'unused', p.id, extract(epoch from l.at)::bigint::text, null, greatest(l.at + interval '12 months', p_now + interval '30 days')
    from public.profiles p cross join lateral (select private.last_active(p.id) as at) l
    where p.created_at + interval '11 months' <= p_now and l.at + interval '11 months' <= p_now
      and not exists (select 1 from public.admins a where a.user_id = p.id)
  )
  select r.kind, r.user_id, r.ref, r.starts_at, r.deadline, null::int, null::boolean
  from reminders r join public.profiles p on p.id = r.user_id
  where p.email_reminders and p.suspended_at is null and (r.kind <> 'no_group' or not p.on_break)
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

create function private.unsent_emails() returns table (
  kind text, user_id uuid, ref text, starts_at timestamptz, deadline timestamptz, amount int, urgent boolean)
language sql stable security definer set search_path = '' as $$
  select d.* from private.due_emails() d
  left join private.emails e using (kind, user_id, ref)
  where e.sent_at is null and coalesce(e.next_try_at, now()) <= now();
$$;

-- Hands out emails to send. One that is not confirmed as sent comes back later,
-- after a wait that grows from 2 minutes to an hour.
create function public.claim_emails(p_limit int) returns jsonb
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
  left join public.universities un on un.id = p.university_id
  left join public.cities ci on ci.id = un.city_id;
  return v;
end $$;

create function public.email_sent(p_id uuid) returns void
language sql security definer set search_path = '' as $$
  update private.emails set sent_at = now() where id = p_id;
$$;

-- Wakes the send-emails function when there is something to send. The address
-- and the password of the function are kept in the vault, see the README.
create function private.send_emails() returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_url text := (select decrypted_secret from vault.decrypted_secrets where name = 'send_emails_url');
  v_key text := (select decrypted_secret from vault.decrypted_secrets where name = 'send_emails_key');
begin
  delete from private.emails where created_at + interval '60 days' <= now();
  if v_url is null or v_key is null or not exists (select 1 from private.unsent_emails()) then return; end if;
  perform net.http_post(url := v_url, headers := jsonb_build_object('content-type', 'application/json', 'x-key', v_key),
    timeout_milliseconds := 60000);
end $$;

create extension if not exists pg_net;
select cron.schedule('campus-emails', '* * * * *', 'select private.send_emails()');

-- The person's choice --------------------------------------------------------

create function public.set_email_reminders(p_on boolean) returns void
language sql security definer set search_path = '' as $$
  update public.profiles set email_reminders = p_on where id = private.me();
$$;

-- As before, and says whether reminders are on.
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
      'name', c.name, 'open', c.status = 'open', 'needed', c.opens_at_count,
      'waiting', (select count(*) from public.profiles x
                  join public.universities xu on xu.id = x.university_id where xu.city_id = c.id)))
  from public.profiles p
  join public.universities u on u.id = p.university_id
  join public.cities c on c.id = u.city_id
  left join public.private_preferences pp on pp.profile_id = p.id
  where p.id = auth.uid();
$$;

-- As before, and counts the emails that have not gone out.
create or replace function public.admin_overview() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  v_week timestamptz;
  v jsonb;
begin
  perform private.require_admin();
  -- The week of the next meetup that has not ended.
  select date_trunc('week', min(starts_at), 'America/Toronto') into v_week from public.slots where ends_at > now();
  v_week := coalesce(v_week, date_trunc('week', now(), 'America/Toronto'));

  with weeks as (
    select s.id, s.starts_at >= v_week as this_week from public.slots s
    where s.starts_at >= v_week - interval '7 days' and s.starts_at < v_week + interval '7 days'
  ), seats as (
    select mm.status, w.this_week from public.meetup_members mm
    join public.meetups m on m.id = mm.meetup_id join weeks w on w.id = m.slot_id
  )
  select jsonb_build_object(
    'week', (v_week at time zone 'America/Toronto')::date,
    'totals', jsonb_build_object(
      'picked', (select count(distinct a.profile_id) from public.availabilities a join weeks w on w.id = a.slot_id and w.this_week),
      'proposed', (select count(*) from seats where this_week and status <> 'standby'),
      'confirmed', (select count(*) from seats where this_week and status in ('confirmed', 'attended', 'no_show')),
      'came_last_week', (select count(*) from seats where not this_week and status = 'attended')),
    -- More than a few minutes' worth means that sending is broken.
    'unsent_emails', (select count(*) from private.due_emails() d left join private.emails e using (kind, user_id, ref)
      where e.sent_at is null),
    'groups', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'id', m.id, 'city', s.city_id, 'starts_at', s.starts_at, 'offset_min', private.city_offset(s.city_id, s.starts_at),
        'approve_by', s.reconfirm_by, 'language', m.language, 'activity', m.activity,
        'place_id', m.place_id, 'returning', m.previous_meetup_id is not null,
        'people', x.people, 'standby', x.standby, 'open_reports', x.open_reports) order by s.starts_at, m.created_at, m.id), '[]')
      from public.meetups m
      join public.slots s on s.id = m.slot_id
      cross join lateral (
        select
          jsonb_agg(jsonb_build_object('first_name', p.first_name, 'university', u.short_name) order by p.first_name)
            filter (where mm.status = 'invited') as people,
          count(*) filter (where mm.status = 'standby') as standby,
          -- Says that a closer look is needed, without telling about whom.
          count(distinct r.id) as open_reports
        from public.meetup_members mm
        join public.profiles p on p.id = mm.profile_id
        join public.universities u on u.id = p.university_id
        left join public.reports r on r.about_profile = p.id and r.status <> 'closed' and r.about_profile <> auth.uid()
        where mm.meetup_id = m.id and mm.status in ('invited', 'standby')) x
      where m.status = 'proposed'),
    'reports', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'id', id, 'reason', reason, 'created_at', created_at, 'answered', first_reply_at is not null) order by created_at), '[]')
      from public.reports where status <> 'closed' and about_profile is distinct from auth.uid()),
    'messages', (
      select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'body', h.body, 'created_at', x.created_at) order by x.created_at), '[]')
      from private.hidden_messages h join public.messages x on x.id = h.message_id
      where h.reviewed_at is null and x.profile_id <> auth.uid()),
    'requests', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'id', id, 'email', email, 'university', university, 'kind', kind) order by created_at), '[]')
      from public.signup_requests),
    'cities', (select jsonb_agg(jsonb_build_object('id', id, 'name', name) order by status, name) from public.cities),
    'places', (
      select coalesce(jsonb_agg(to_jsonb(pl) - 'checked_by' order by pl.active desc, pl.name), '[]') from public.places pl))
  into v;
  return v;
end $$;

revoke execute on function private.is_urgent, private.last_active, private.due_emails, private.unsent_emails, private.send_emails
  from public, anon, authenticated;
revoke execute on function public.claim_emails, public.email_sent, public.set_email_reminders from public, anon, authenticated;
grant execute on function public.set_email_reminders to authenticated;
grant execute on function public.claim_emails, public.email_sent to service_role;
