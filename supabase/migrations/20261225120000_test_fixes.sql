-- Fixes from a full test of the app before the first deployment.

-- One person, one account --------------------------------------------------

-- A university address with a + is a second name for the same mailbox, so it would
-- let one student hold several accounts, or come back after a suspension.
create or replace function private.university_for(p_email text) returns text
language sql stable security definer set search_path = '' as $$
  select u.id from public.universities u, unnest(u.email_domains) d
  where split_part(p_email, '@', 1) not like '%+%'
    and (split_part(lower(p_email), '@', 2) = d or split_part(lower(p_email), '@', 2) like '%.' || d)
  limit 1;
$$;

-- The address proves that the person is a student, so it cannot be swapped for
-- another one afterwards. The app never does it, but Supabase Auth allows it.
create function private.keep_email() returns trigger
language plpgsql set search_path = '' as $$
begin
  raise exception 'email_fixed';
end $$;
create trigger keep_email before update on auth.users
  for each row when (old.email is distinct from new.email or coalesce(new.email_change, '') <> '')
  execute function private.keep_email();

-- Reports -------------------------------------------------------------------

-- Room for a long report and what is added to it later. Each part has its own limit.
alter table public.reports drop constraint reports_details_check;
alter table public.reports add constraint reports_details_check check (char_length(details) <= 20000);

create or replace function public.send_report(
  p_id uuid, p_person uuid, p_meetup uuid, p_message uuid, p_reason text, p_details text, p_block boolean) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_me uuid := private.me();
  v_copy text;
begin
  if private.seat(p_meetup, v_me) is null or (private.seat(p_meetup, v_me)).status = 'standby' then
    perform private.fail('not_in_group');
  end if;
  if p_person is not null and not private.shared_group(v_me, p_person) then
    perform private.fail('not_in_group');
  end if;
  if p_message is not null then
    select coalesce(h.body, x.body) into v_copy
    from public.messages x left join private.hidden_messages h on h.message_id = x.id
    where x.id = p_message and x.meetup_id = p_meetup and x.profile_id = p_person;
  end if;
  if char_length(p_details) > 4000 then perform private.fail('bad_report'); end if;
  -- Each report emails the team, so one person cannot send them without end.
  if (select count(*) from public.reports
      where from_profile = v_me and created_at > now() - interval '1 day' and id <> p_id) >= 20 then
    perform private.fail('slow_down');
  end if;
  insert into public.reports (id, from_profile, about_profile, meetup_id, reason, details, message_copy)
  values (p_id, v_me, p_person, p_meetup, p_reason, trim(p_details), v_copy)
  on conflict (id) do nothing;
  if p_block and p_person is not null then perform public.block_person(p_person); end if;
end $$;

-- As before, and with a limit.
create or replace function public.request_signup_help(p_email text, p_university text, p_kind text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  p_email := lower(trim(p_email));
  p_university := trim(p_university);
  if p_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' or char_length(p_email) > 254 then
    perform private.fail('bad_email');
  end if;
  if char_length(p_university) not between 2 and 120 then perform private.fail('bad_university'); end if;
  -- Anyone can call this without an account, so it stops well before it could fill the table.
  if (select count(*) from public.signup_requests where created_at > now() - interval '1 hour') >= 100 then
    perform private.fail('slow_down');
  end if;
  -- Same answer whether or not the address is already there.
  insert into public.signup_requests (email, university, kind)
  values (p_email, p_university, p_kind) on conflict do nothing;
end $$;

-- A second answer from the team, more than a week after the first, was never emailed.
alter table public.reports add column replied_at timestamptz;
update public.reports set replied_at = coalesce(closed_at, first_reply_at);

create or replace function public.admin_reply(p_report uuid, p_reply text, p_close boolean) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_admin();
  p_reply := trim(p_reply);
  if char_length(p_reply) not between 1 and 2000 then perform private.fail('reply_needed'); end if;
  update public.reports
  set reply = p_reply,
      first_reply_at = coalesce(first_reply_at, now()),
      replied_at = now(),
      status = case when p_close then 'closed' else 'reading' end,
      closed_at = case when p_close then now() end
  where id = p_report and status <> 'closed' and about_profile is distinct from auth.uid();
  if not found then perform private.fail('report_closed'); end if;
  perform private.log_action(case when p_close then 'closed' else 'replied' end, p_report);
end $$;

-- As before, and looks at the last answer.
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

-- People acting at the same instant -----------------------------------------
-- These three change a person first and their groups after. An answer does the
-- opposite, so the two could block each other and one failed. They now take hold
-- of the groups first, always in the same order.

create or replace function private.delete_account(p_user uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_groups uuid[];
  v_group uuid;
begin
  select array_agg(meetup_id) into v_groups from public.meetup_members
  where profile_id = p_user and status in ('invited', 'confirmed', 'standby');
  perform 1 from public.meetups where id = any (v_groups) order by id for update;
  delete from public.reports where from_profile = p_user and status = 'closed';
  delete from public.signup_requests where email = (select lower(email) from auth.users where id = p_user);
  delete from auth.users where id = p_user;
  foreach v_group in array coalesce(v_groups, '{}') loop
    perform private.settle_meetup(v_group);
  end loop;
end $$;

create or replace function public.block_person(p_person uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_me uuid := private.me();
  r record;
begin
  if not private.shared_group(v_me, p_person) then perform private.fail('not_in_group'); end if;
  perform 1 from public.meetups where id in (
    select meetup_id from public.meetup_members where profile_id = v_me) order by id for update;
  insert into public.blocks (from_profile, to_profile) values (v_me, p_person) on conflict do nothing;
  for r in
    select m.id from public.meetups m
    join public.slots s on s.id = m.slot_id
    join public.meetup_members a on a.meetup_id = m.id and a.profile_id = v_me
    join public.meetup_members b on b.meetup_id = m.id and b.profile_id = p_person
    where s.starts_at > now() and m.status in ('proposed', 'approved', 'inviting', 'confirmed')
      and a.status in ('invited', 'confirmed', 'standby') and b.status in ('invited', 'confirmed', 'standby')
  loop
    update public.meetup_members set status = 'cancelled' where meetup_id = r.id and profile_id = v_me;
    update public.profiles set priority = priority + 1 where id = v_me;
    perform private.settle_meetup(r.id);
  end loop;
end $$;

create or replace function public.admin_set_suspended(p_report uuid, p_on boolean) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_person uuid;
  v_group uuid;
begin
  perform private.require_admin();
  select about_profile into v_person from public.reports
  where id = p_report and about_profile is distinct from auth.uid();
  if v_person is null then perform private.fail('no_person'); end if;

  perform 1 from public.meetups where id in (
    select meetup_id from public.meetup_members where profile_id = v_person) order by id for update;
  update public.profiles set suspended_at = case when p_on then coalesce(suspended_at, now()) end where id = v_person;
  perform private.log_action(case when p_on then 'suspended' else 'suspension_lifted' end, p_report);
  if not p_on then return; end if;

  -- They leave every group that has not met yet, and their choices for later.
  delete from public.availabilities a using public.slots s
  where a.profile_id = v_person and s.id = a.slot_id and s.matched_at is null;
  for v_group in
    update public.meetup_members mm set status = 'cancelled'
    from public.meetups m join public.slots s on s.id = m.slot_id
    where mm.profile_id = v_person and mm.meetup_id = m.id and s.ends_at > now()
      and m.status in ('proposed', 'approved', 'inviting', 'confirmed')
      and mm.status in ('invited', 'confirmed', 'standby')
    returning m.id
  loop
    perform private.settle_meetup(v_group);
  end loop;
end $$;

revoke execute on function private.keep_email from public, anon, authenticated;
