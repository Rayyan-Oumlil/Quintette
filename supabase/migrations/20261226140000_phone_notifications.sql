-- Notifications on the iPhone. They say what the emails say, plus new messages in a
-- group's chat. Apple gives each phone an address (token) and delivers them.

create table private.devices (
  token text primary key check (token ~ '^[0-9a-f]{64,200}$'),
  user_id uuid not null references auth.users on delete cascade,
  -- Signing out ends the session, and the phone hears nothing more.
  session_id uuid not null,
  messages boolean not null default true,
  created_at timestamptz not null default now()
);
create index on private.devices (user_id);

-- What went out, as private.emails does: no text.
create table private.pushes (
  id uuid not null unique default gen_random_uuid(),
  kind text not null,
  user_id uuid not null references auth.users on delete cascade,
  ref text not null,
  tries int not null default 1,
  next_try_at timestamptz not null,
  sent_at timestamptz,
  created_at timestamptz not null default now(),
  primary key (kind, user_id, ref)
);
create index on private.pushes (user_id);

-- Apple refuses a server that renews its proof more than once every 20 minutes,
-- so the function keeps it here between two runs.
create table private.push_auth (
  one boolean primary key default true check (one),
  token text not null,
  made_at timestamptz not null default now()
);

alter table private.devices enable row level security;
alter table private.pushes enable row level security;
alter table private.push_auth enable row level security;
revoke all on private.devices, private.pushes, private.push_auth from anon, authenticated;

-- What due_emails was, now for emails and phones: everything that is true right now.
-- Each of the two then applies the person's choice.
create function private.due_notices(p_now timestamptz default now()) returns table (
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
      and exists (
        select 1 from (select kind, user_id, ref, sent_at from private.emails
          union all select kind, user_id, ref, sent_at from private.pushes) e
        where e.kind = 'invited' and e.user_id = x.profile_id
          and e.ref = x.meetup_id::text and e.sent_at <= p_now - interval '6 hours')
    union all
    -- reconfirm_from is midnight. The reminder waits for the morning.
    select 'reconfirm', profile_id, meetup_id::text, starts_at, reconfirm_by
    from seats where group_status in ('inviting', 'confirmed') and status = 'confirmed'
      and reconfirmed_at is null and p_now >= reconfirm_from + interval '8 hours' and p_now < reconfirm_by
    union all
    select 'feedback', profile_id, meetup_id::text, starts_at, null
    from seats x where group_status = 'completed' and status = 'confirmed' and contested_at is null
      and not exists (select 1 from public.meet_again a where a.meetup_id = x.meetup_id and a.profile_id = x.profile_id)
    union all
    -- One for the week, when none of the person's times worked.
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
  where p.suspended_at is null and (r.kind not in ('no_group', 'city_open') or not p.on_break)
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

create or replace function private.due_emails(p_now timestamptz default now()) returns table (
  kind text, user_id uuid, ref text, starts_at timestamptz, deadline timestamptz, amount int, urgent boolean)
language sql stable security definer set search_path = '' as $$
  select n.* from private.due_notices(p_now) n
  where n.kind not in ('invited', 'answer_soon', 'reconfirm', 'feedback', 'no_group', 'city_open')
    or exists (select 1 from public.profiles p where p.id = n.user_id and p.email_reminders);
$$;

create function private.live_devices() returns setof private.devices
language sql stable security definer set search_path = '' as $$
  select d.* from private.devices d
  where exists (select 1 from auth.sessions s where s.id = d.session_id and s.user_id = d.user_id);
$$;

-- Bad news about the account goes by email only: others may see a locked screen.
create function private.due_pushes(p_now timestamptz default now()) returns table (
  kind text, user_id uuid, ref text, starts_at timestamptz, deadline timestamptz)
language sql stable security definer set search_path = '' as $$
  select n.kind, n.user_id, n.ref, n.starts_at, n.deadline
  from private.due_notices(p_now) n
  where n.kind in ('invited', 'answer_soon', 'reconfirm', 'feedback', 'no_group', 'city_open', 'cancelled', 'reply')
    and exists (select 1 from private.live_devices() d where d.user_id = n.user_id)
  union all
  -- At most one an hour for each group, and none to someone who is writing there.
  select distinct 'message', mm.profile_id,
    x.meetup_id || ':' || extract(epoch from date_trunc('hour', x.created_at))::bigint,
    null::timestamptz, null::timestamptz
  from public.messages x
  join public.meetup_members mm on mm.meetup_id = x.meetup_id and mm.profile_id <> x.profile_id
  where x.created_at > p_now - interval '10 minutes' and x.hidden_at is null
    and exists (select 1 from private.live_devices() d where d.user_id = mm.profile_id and d.messages)
    and private.can_chat(x.meetup_id, mm.profile_id) and not private.is_blocked(x.profile_id, mm.profile_id)
    and not exists (select 1 from public.messages y where y.meetup_id = x.meetup_id
      and y.profile_id = mm.profile_id and y.created_at > p_now - interval '10 minutes');
$$;

create function private.unsent_pushes() returns table (
  kind text, user_id uuid, ref text, starts_at timestamptz, deadline timestamptz)
language sql stable security definer set search_path = '' as $$
  select d.* from private.due_pushes() d
  left join private.pushes e using (kind, user_id, ref)
  where e.sent_at is null and coalesce(e.next_try_at, now()) <= now();
$$;

-- The app calls this at each start, since Apple can change the address.
create function public.save_device(p_token text, p_messages boolean) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_me uuid := private.me();
  v_session uuid := (auth.jwt() ->> 'session_id')::uuid;
begin
  if p_token !~ '^[0-9a-f]{64,200}$' or v_session is null then perform private.fail('bad_device'); end if;
  -- The app already shows what is due now. Only what comes next is announced.
  if not exists (select 1 from private.live_devices() d where d.user_id = v_me) then
    insert into private.pushes as e (kind, user_id, ref, next_try_at, sent_at)
    select n.kind, n.user_id, n.ref, now(), now() from private.due_notices() n where n.user_id = v_me
    on conflict (kind, user_id, ref) do update set sent_at = coalesce(e.sent_at, now());
  end if;
  insert into private.devices as d (token, user_id, session_id, messages)
  values (p_token, v_me, v_session, p_messages)
  on conflict (token) do update set user_id = v_me, session_id = v_session, messages = p_messages,
    created_at = case when d.user_id = v_me then d.created_at else now() end;
  delete from private.devices where user_id = v_me and token not in (
    select token from private.devices where user_id = v_me
    order by (token = p_token) desc, created_at desc limit 5);
end $$;

create function public.forget_device(p_token text) returns void
language sql security definer set search_path = '' as $$
  delete from private.devices where token = p_token and user_id = auth.uid();
$$;

-- Hands out what to send, and tries again later as claim_emails does.
create function public.claim_pushes(p_limit int) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v jsonb;
begin
  with due as materialized (
    select * from private.unsent_pushes()
    order by array_position(array['cancelled', 'message'], kind), deadline limit p_limit
  ), claimed as (
    insert into private.pushes as e (kind, user_id, ref, next_try_at)
    select kind, user_id, ref, now() + interval '2 minutes' from due
    on conflict (kind, user_id, ref) do update
    set tries = e.tries + 1, next_try_at = now() + least(60, 2 ^ least(e.tries + 1, 6)) * interval '1 minute'
    where e.sent_at is null and e.next_try_at <= now()
    returning e.id, e.kind, e.user_id, e.ref
  )
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', c.id, 'kind', c.kind, 'locale', p.locale, 'time_zone', ci.time_zone,
    'starts_at', d.starts_at, 'deadline', d.deadline,
    'tokens', (select jsonb_agg(l.token) from private.live_devices() l
      where l.user_id = c.user_id and (c.kind <> 'message' or l.messages)))), '[]')
  into v
  from claimed c
  join due d using (kind, user_id, ref)
  join public.profiles p on p.id = c.user_id
  join public.cities ci on ci.id = p.city_id;
  return jsonb_build_object('pushes', v,
    'auth', (select token from private.push_auth where made_at > now() - interval '45 minutes'));
end $$;

create function public.save_push_auth(p_token text) returns void
language sql security definer set search_path = '' as $$
  insert into private.push_auth (token) values (p_token)
  on conflict (one) do update set token = excluded.token, made_at = now();
$$;

-- p_gone: the addresses that Apple no longer knows, for example after the app was removed.
create function public.push_sent(p_id uuid, p_gone text[]) returns void
language sql security definer set search_path = '' as $$
  update private.pushes set sent_at = now() where id = p_id;
  delete from private.devices where token = any (p_gone);
$$;

-- Wakes the send-pushes function, as send_emails does for emails.
create function private.send_pushes() returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_url text := (select decrypted_secret from vault.decrypted_secrets where name = 'send_pushes_url');
  v_key text := (select decrypted_secret from vault.decrypted_secrets where name = 'send_pushes_key');
begin
  delete from private.pushes where created_at + interval '60 days' <= now();
  delete from private.devices d where not exists (
    select 1 from auth.sessions s where s.id = d.session_id and s.user_id = d.user_id);
  if v_url is null or v_key is null or not exists (select 1 from private.unsent_pushes()) then return; end if;
  perform net.http_post(url := v_url, headers := jsonb_build_object('content-type', 'application/json', 'x-key', v_key),
    timeout_milliseconds := 60000);
end $$;

select cron.schedule('campus-pushes', '* * * * *', 'select private.send_pushes()');

-- As before, with the phones that receive notifications and what they received.
create or replace function public.export_my_data() returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'email', (select email from auth.users where id = private.me()),
    'profile', (select to_jsonb(p) from public.profiles p where id = auth.uid()),
    'preferences', (select to_jsonb(p) - 'profile_id' from public.private_preferences p where profile_id = auth.uid()),
    'consents', (select jsonb_agg(to_jsonb(c) - 'profile_id') from public.consents c where profile_id = auth.uid()),
    'choices', (select jsonb_agg(jsonb_build_object('starts_at', s.starts_at, 'activities', a.activities, 'status', a.status))
      from public.availabilities a join public.slots s on s.id = a.slot_id where a.profile_id = auth.uid()),
    'groups', (select jsonb_agg(jsonb_build_object('starts_at', s.starts_at, 'my_status', mm.status))
      from public.meetup_members mm join public.meetups m on m.id = mm.meetup_id
      join public.slots s on s.id = m.slot_id
      where mm.profile_id = auth.uid() and m.status not in ('proposed', 'approved')),
    'messages', (select jsonb_agg(jsonb_build_object('created_at', x.created_at, 'body', coalesce(h.body, x.body)))
      from public.messages x left join private.hidden_messages h on h.message_id = x.id where x.profile_id = auth.uid()),
    'see_again', (select jsonb_agg(jsonb_build_object('meetup_id', f.meetup_id, 'person_id', f.to_profile, 'see_again', f.see_again))
      from public.feedback f where f.from_profile = auth.uid()),
    'attendance_answers', (select jsonb_agg(jsonb_build_object('meetup_id', v.meetup_id, 'person_id', v.about_profile, 'came', v.came))
      from public.attendance_votes v where v.from_profile = auth.uid()),
    'meet_again', (select jsonb_agg(to_jsonb(ma) - 'profile_id') from public.meet_again ma where profile_id = auth.uid()),
    'blocked_people', (select jsonb_agg(to_profile) from public.blocks where from_profile = auth.uid()),
    'reports', (select jsonb_agg(jsonb_build_object('created_at', r.created_at, 'reason', r.reason, 'details', r.details, 'status', r.status))
      from public.reports r where r.from_profile = auth.uid()),
    'emails', (select jsonb_agg(jsonb_build_object('kind', e.kind, 'sent_at', e.sent_at))
      from private.emails e where e.user_id = auth.uid()),
    'phones', (select jsonb_agg(jsonb_build_object('address', d.token, 'messages', d.messages, 'created_at', d.created_at))
      from private.devices d where d.user_id = auth.uid()),
    'notifications', (select jsonb_agg(jsonb_build_object('kind', n.kind, 'sent_at', n.sent_at))
      from private.pushes n where n.user_id = auth.uid()));
$$;

revoke execute on function private.due_notices, private.due_emails, private.live_devices, private.due_pushes,
  private.unsent_pushes, private.send_pushes from public, anon, authenticated;
revoke execute on function public.save_device, public.forget_device, public.claim_pushes, public.save_push_auth,
  public.push_sent from public, anon, authenticated;
grant execute on function public.save_device, public.forget_device to authenticated;
grant execute on function public.claim_pushes, public.save_push_auth, public.push_sent to service_role;
