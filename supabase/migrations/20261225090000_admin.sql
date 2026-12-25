-- What the admin page can do. Every function asks for an admin who has passed
-- the second sign-in step, and every action on a person or report is recorded.

alter table public.profiles add column suspended_at timestamptz;
alter table public.reports add column closed_at timestamptz;
alter table private.hidden_messages add column reviewed_at timestamptz;

create table public.moderation_log (
  id bigint generated always as identity primary key,
  report_id uuid references public.reports on delete cascade,
  admin_id uuid references auth.users on delete set null,
  action text not null check (action in (
    'opened', 'replied', 'closed', 'suspended', 'suspension_lifted', 'message_shown', 'message_kept_hidden')),
  created_at timestamptz not null default now()
);
create index on public.moderation_log (report_id);
create index on public.moderation_log (admin_id);
alter table public.moderation_log enable row level security;
revoke all on public.moderation_log from anon, authenticated;

create function private.log_action(p_action text, p_report uuid default null) returns void
language sql security definer set search_path = '' as $$
  insert into public.moderation_log (report_id, admin_id, action) values (p_report, auth.uid(), p_action);
$$;

-- Lets the page refuse a person before asking for the second step.
create function public.is_admin() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.admins where user_id = auth.uid());
$$;

-- Suspension ----------------------------------------------------------------

-- Matching already skips paused people. A suspended person stays paused whatever
-- else changes their pause, such as contesting a no-show.
create function private.keep_suspended() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.suspended_at is not null then
    new.paused_until := '9999-12-31';
  elsif old.suspended_at is not null then
    new.paused_until := null;
  end if;
  return new;
end $$;
create trigger keep_suspended before update on public.profiles
  for each row execute function private.keep_suspended();

-- As before, and closed to suspended people, including for past groups.
create or replace function private.can_chat(p_meetup uuid, p_profile uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1
    from public.meetup_members mm
    join public.meetups m on m.id = mm.meetup_id
    join public.slots s on s.id = m.slot_id
    join public.profiles p on p.id = mm.profile_id
    where mm.meetup_id = p_meetup and mm.profile_id = p_profile
      and mm.status in ('confirmed', 'attended', 'no_show')
      and m.status in ('confirmed', 'completed')
      and p.suspended_at is null
      and now() < s.ends_at + interval '30 days');
$$;

-- As before, and says when the person is suspended.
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

create function public.admin_set_suspended(p_report uuid, p_on boolean) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_person uuid;
  v_group uuid;
begin
  perform private.require_admin();
  select about_profile into v_person from public.reports
  where id = p_report and about_profile is distinct from auth.uid();
  if v_person is null then perform private.fail('no_person'); end if;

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

-- Reports -------------------------------------------------------------------

-- An admin never sees a report about themselves. Another admin must handle it.
create function public.admin_get_report(p_report uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v jsonb;
begin
  perform private.require_admin();
  select jsonb_build_object(
    'id', r.id, 'reason', r.reason, 'created_at', r.created_at,
    'status', case when r.status = 'received' then 'reading' else r.status end,
    'details', r.details, 'message', r.message_copy, 'reply', r.reply,
    'from', f.first_name, 'from_locale', f.locale, 'about', a.first_name, 'suspended', a.suspended_at is not null,
    'about_reports', (select count(*) from public.reports x where x.about_profile = r.about_profile and x.id <> r.id),
    'log', (select coalesce(jsonb_agg(jsonb_build_object('action', l.action, 'at', l.created_at) order by l.id), '[]')
            from public.moderation_log l where l.report_id = r.id))
  into v
  from public.reports r
  left join public.profiles f on f.id = r.from_profile
  left join public.profiles a on a.id = r.about_profile
  where r.id = p_report and r.about_profile is distinct from auth.uid();
  if v is null then perform private.fail('no_report'); end if;

  update public.reports set status = 'reading' where id = p_report and status = 'received';
  perform private.log_action('opened', p_report);
  return v;
end $$;

-- The person who reported reads the reply in the app.
create function public.admin_reply(p_report uuid, p_reply text, p_close boolean) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_admin();
  p_reply := trim(p_reply);
  if char_length(p_reply) not between 1 and 2000 then perform private.fail('reply_needed'); end if;
  update public.reports
  set reply = p_reply,
      first_reply_at = coalesce(first_reply_at, now()),
      status = case when p_close then 'closed' else 'reading' end,
      closed_at = case when p_close then now() end
  where id = p_report and status <> 'closed' and about_profile is distinct from auth.uid();
  if not found then perform private.fail('report_closed'); end if;
  perform private.log_action(case when p_close then 'closed' else 'replied' end, p_report);
end $$;

-- Messages hidden by the word filter wait for a person.
create function public.admin_review_message(p_message uuid, p_show boolean) returns void
language plpgsql security definer set search_path = '' as $$
declare v_body text;
begin
  perform private.require_admin();
  update private.hidden_messages set reviewed_at = now()
  where message_id = p_message and reviewed_at is null returning body into v_body;
  if v_body is null then perform private.fail('message_reviewed'); end if;
  if p_show then
    update public.messages set body = v_body, hidden_at = null where id = p_message;
    delete from private.hidden_messages where message_id = p_message;
  end if;
  perform private.log_action(case when p_show then 'message_shown' else 'message_kept_hidden' end);
end $$;

-- Closed reports are kept for 24 months.
create function private.forget_old_reports(p_now timestamptz default now()) returns void
language sql security definer set search_path = '' as $$
  delete from public.reports where status = 'closed' and closed_at + interval '24 months' <= p_now;
$$;
select cron.schedule('campus-forget-reports', '17 8 * * *', 'select private.forget_old_reports()');

-- Places and sign-up requests -----------------------------------------------

-- A null id adds a place. p_visited says that a person has just been there.
create function public.admin_save_place(
  p_id uuid, p_city text, p_name text, p_address text, p_area_fr text, p_area_en text,
  p_landmark_fr text, p_landmark_en text, p_activities text[], p_active boolean, p_visited boolean) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_admin();
  if '' in (trim(p_name), trim(p_address), trim(p_area_fr), trim(p_area_en)) or cardinality(p_activities) = 0 then
    perform private.fail('place_incomplete');
  end if;
  insert into public.places as pl (id, city_id, name, address, area_fr, area_en, landmark_fr, landmark_en,
    activities, active, checked_at, checked_by)
  values (coalesce(p_id, gen_random_uuid()), p_city, trim(p_name), trim(p_address), trim(p_area_fr), trim(p_area_en),
    trim(p_landmark_fr), trim(p_landmark_en), p_activities, p_active,
    case when p_visited then now() end, case when p_visited then auth.uid()::text end)
  on conflict (id) do update set
    name = excluded.name, address = excluded.address, area_fr = excluded.area_fr, area_en = excluded.area_en,
    landmark_fr = excluded.landmark_fr, landmark_en = excluded.landmark_en, activities = excluded.activities,
    active = excluded.active,
    checked_at = coalesce(excluded.checked_at, pl.checked_at), checked_by = coalesce(excluded.checked_by, pl.checked_by);
end $$;

-- Once the person has been answered by email, their address is not kept.
create function public.admin_close_signup_request(p_request uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_admin();
  delete from public.signup_requests where id = p_request;
end $$;

-- The page itself -----------------------------------------------------------

create function public.admin_overview() returns jsonb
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

-- As before, and refuses a group that lost someone since it was formed.
create or replace function private.approve_group(p_meetup uuid, p_place uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if (select count(*) from public.meetup_members where meetup_id = p_meetup and status = 'invited') < 5 then
    perform private.fail('group_too_small');
  end if;
  update public.meetups m set status = 'approved', place_id = pl.id
  from public.places pl, public.slots s
  where m.id = p_meetup and m.status = 'proposed' and s.id = m.slot_id
    and pl.id = p_place and pl.city_id = s.city_id and pl.active and pl.checked_at is not null;
  if not found then perform private.fail('place_not_checked'); end if;
end $$;

revoke execute on function
  private.log_action, private.keep_suspended, private.forget_old_reports, private.approve_group from public, anon, authenticated;
revoke execute on function
  public.is_admin, public.admin_overview, public.admin_get_report, public.admin_reply, public.admin_set_suspended,
  public.admin_review_message, public.admin_save_place, public.admin_close_signup_request from public, anon;
grant execute on function
  public.is_admin, public.admin_overview, public.admin_get_report, public.admin_reply, public.admin_set_suspended,
  public.admin_review_message, public.admin_save_place, public.admin_close_signup_request to authenticated;
