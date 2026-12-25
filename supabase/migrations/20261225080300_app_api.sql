-- Everything the app can do. Each function acts only for the signed-in person.
-- Errors use short codes in the message, which the app turns into words.

create function private.fail(p_code text) returns void
language plpgsql immutable set search_path = '' as $$
begin
  raise exception using errcode = 'P0001', message = p_code;
end $$;

create function private.me() returns uuid
language plpgsql stable security definer set search_path = '' as $$
declare v uuid := auth.uid();
begin
  if v is null or not exists (select 1 from public.profiles where id = v) then
    perform private.fail('no_profile');
  end if;
  return v;
end $$;

-- Sign-up -------------------------------------------------------------------

create function private.university_for(p_email text) returns text
language sql stable security definer set search_path = '' as $$
  select u.id from public.universities u, unnest(u.email_domains) d
  where split_part(lower(p_email), '@', 2) = d or split_part(lower(p_email), '@', 2) like '%.' || d
  limit 1;
$$;

create function public.is_university_email(p_email text) returns boolean
language sql stable security definer set search_path = '' as $$
  select private.university_for(trim(p_email)) is not null;
$$;

-- Supabase Auth calls this before it creates an account.
create function public.hook_before_user_created(event jsonb) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if private.university_for(event -> 'user' ->> 'email') is null then
    return jsonb_build_object('error',
      jsonb_build_object('http_code', 403, 'message', 'unknown_domain'));
  end if;
  return '{}'::jsonb;
end $$;

create function public.request_signup_help(p_email text, p_university text, p_kind text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  p_email := lower(trim(p_email));
  p_university := trim(p_university);
  if p_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' or char_length(p_email) > 254 then
    perform private.fail('bad_email');
  end if;
  if char_length(p_university) not between 2 and 120 then perform private.fail('bad_university'); end if;
  -- Same answer whether or not the address is already there.
  insert into public.signup_requests (email, university, kind)
  values (p_email, p_university, p_kind) on conflict do nothing;
end $$;

create function public.save_profile(
  p_first_name text, p_languages text[], p_interests text[], p_locale text,
  p_women_only boolean, p_consents text[], p_text_version text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_id uuid := auth.uid();
  v_email text;
  v_university text;
  v_new boolean;
  v_had_women_only boolean;
begin
  p_first_name := regexp_replace(trim(p_first_name), '\s+', ' ', 'g');
  if p_first_name !~ '^[[:alpha:]][[:alpha:] ''’.-]{0,29}$' then perform private.fail('bad_first_name'); end if;

  select email into v_email from auth.users where id = v_id and email_confirmed_at is not null;
  v_university := private.university_for(v_email);
  if v_university is null then perform private.fail('unknown_domain'); end if;

  v_new := not exists (select 1 from public.profiles where id = v_id);
  if v_new and not (array['age_18', 'student', 'terms', 'matching'] <@ p_consents) then
    perform private.fail('consent_missing');
  end if;
  select coalesce((select women_only from public.private_preferences where profile_id = v_id), false)
  into v_had_women_only;
  if p_women_only and not v_had_women_only and 'women_only' <> all (p_consents) then
    perform private.fail('consent_missing');
  end if;

  insert into public.profiles as p (id, first_name, university_id, languages, interests, locale)
  values (v_id, p_first_name, v_university, p_languages, p_interests, p_locale)
  on conflict (id) do update set first_name = excluded.first_name, languages = excluded.languages,
    interests = excluded.interests, locale = excluded.locale;

  insert into public.private_preferences (profile_id, women_only, consent_at)
  values (v_id, p_women_only, case when p_women_only then now() end)
  on conflict (profile_id) do update set women_only = excluded.women_only,
    consent_at = case when excluded.women_only
      then coalesce(public.private_preferences.consent_at, excluded.consent_at) end;

  if v_new then
    insert into public.consents (profile_id, type, text_version)
    select v_id, t, p_text_version from unnest(array['age_18', 'student', 'terms', 'matching']) t;
  end if;
  if p_women_only and not v_had_women_only then
    insert into public.consents (profile_id, type, text_version) values (v_id, 'women_only', p_text_version);
  elsif v_had_women_only and not p_women_only then
    update public.consents set withdrawn_at = now()
    where profile_id = v_id and type = 'women_only' and withdrawn_at is null;
  end if;
end $$;

-- Null when the person has no profile yet.
create function public.get_me() returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'id', p.id,
    'first_name', p.first_name,
    'languages', p.languages,
    'interests', p.interests,
    'locale', p.locale,
    'women_only', coalesce(pp.women_only, false),
    'on_break', p.on_break,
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

create function public.set_break(p_on boolean) returns void
language sql security definer set search_path = '' as $$
  update public.profiles set on_break = p_on where id = private.me();
$$;

create function public.set_locale(p_locale text) returns void
language sql security definer set search_path = '' as $$
  update public.profiles set locale = p_locale where id = private.me();
$$;

-- This week -----------------------------------------------------------------

-- Minutes between UTC and the city, so the app shows the city's time on any phone.
create function private.city_offset(p_city text, p_at timestamptz) returns int
language sql stable security definer set search_path = '' as $$
  select (extract(epoch from (p_at at time zone time_zone) - (p_at at time zone 'UTC')) / 60)::int
  from public.cities where id = p_city;
$$;

create function public.get_week() returns jsonb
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
  join public.universities u on u.city_id = s.city_id
  join public.profiles p on p.university_id = u.id and p.id = private.me()
  left join public.availabilities a on a.slot_id = s.id and a.profile_id = p.id
  left join lateral (
    select mm.status as seat, m.status
    from public.meetup_members mm join public.meetups m on m.id = mm.meetup_id
    where m.slot_id = s.id and mm.profile_id = p.id
      and m.status in ('inviting', 'confirmed', 'cancelled')) g on true
  where s.opens_at <= now() and s.starts_at > now();
$$;

-- Replaces the person's choices among the times that are still open.
create function public.save_choices(p_slots uuid[], p_activities text[]) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_me uuid := private.me();
  v_open uuid[];
begin
  select coalesce(array_agg(s.id), '{}') into v_open
  from public.slots s
  join public.universities u on u.city_id = s.city_id
  join public.profiles p on p.university_id = u.id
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

-- My group ------------------------------------------------------------------

create function private.seat(p_meetup uuid, p_profile uuid) returns public.meetup_members
language sql stable security definer set search_path = '' as $$
  select * from public.meetup_members where meetup_id = p_meetup and profile_id = p_profile;
$$;

-- Groups the person was invited to, from this week back to 30 days ago.
-- Other people's names appear only to those who hold or are offered a seat.
create function public.get_groups() returns jsonb
language sql stable security definer set search_path = '' as $$
  with mine as (
    select m.*, s.city_id, s.starts_at, s.ends_at, s.reconfirm_from, s.reconfirm_by,
      mm.status as my_status, mm.respond_by, mm.reconfirmed_at, mm.contested_at,
      mm.status in ('invited', 'confirmed', 'attended', 'no_show') as seated,
      mm.status in ('confirmed', 'attended', 'no_show') as holds
    from public.meetup_members mm
    join public.meetups m on m.id = mm.meetup_id
    join public.slots s on s.id = m.slot_id
    where mm.profile_id = private.me()
      and m.status in ('inviting', 'confirmed', 'completed', 'cancelled')
      and s.ends_at > now() - interval '30 days')
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', g.id, 'status', g.status, 'my_status', g.my_status,
    'starts_at', g.starts_at, 'ends_at', g.ends_at,
    'offset_min', private.city_offset(g.city_id, g.starts_at),
    'respond_by', g.respond_by,
    'reconfirm_from', g.reconfirm_from, 'reconfirm_by', g.reconfirm_by,
    'reconfirmed', g.reconfirmed_at is not null,
    'contested', g.contested_at is not null,
    'language', g.language, 'activity', g.activity,
    'returning', g.previous_meetup_id is not null,
    'gave_feedback', exists (
      select 1 from public.meet_again ma where ma.meetup_id = g.id and ma.profile_id = auth.uid()),
    'area_fr', pl.area_fr, 'area_en', pl.area_en,
    'place', case when g.holds and g.status in ('inviting', 'confirmed') then jsonb_build_object(
      'name', pl.name, 'address', pl.address,
      'landmark_fr', pl.landmark_fr, 'landmark_en', pl.landmark_en) end,
    'members', case when g.seated then (
      select coalesce(jsonb_agg(jsonb_build_object(
        'id', p.id, 'first_name', p.first_name, 'university', u.short_name, 'languages', p.languages)
        order by o.created_at, p.id), '[]')
      from public.meetup_members o
      join public.profiles p on p.id = o.profile_id
      join public.universities u on u.id = p.university_id
      where o.meetup_id = g.id and o.status in ('invited', 'confirmed', 'attended', 'no_show')) else '[]' end,
    'mutual', case when g.seated and g.previous_meetup_id is not null then (
      select coalesce(jsonb_agg(p.first_name order by p.first_name), '[]')
      from public.feedback f
      join public.feedback b on b.meetup_id = f.meetup_id
        and b.from_profile = f.to_profile and b.to_profile = f.from_profile and b.see_again
      join public.meetup_members o on o.meetup_id = g.id and o.profile_id = f.to_profile
        and o.status in ('invited', 'confirmed')
      join public.profiles p on p.id = f.to_profile
      where f.meetup_id = g.previous_meetup_id and f.from_profile = auth.uid() and f.see_again) else '[]' end
    ) order by g.starts_at desc), '[]')
  from mine g left join public.places pl on pl.id = g.place_id;
$$;

create function public.respond(p_meetup uuid, p_coming boolean) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_me uuid := private.me();
  v_seat public.meetup_members;
  v_slot public.slots;
begin
  perform 1 from public.meetups where id = p_meetup for update;
  v_seat := private.seat(p_meetup, v_me);
  select s.* into v_slot from public.slots s join public.meetups m on m.slot_id = s.id
  where m.id = p_meetup and m.status in ('inviting', 'confirmed') and s.starts_at > now();
  if v_seat is null or v_slot is null then perform private.fail('group_closed'); end if;

  if p_coming then
    if v_seat.status = 'confirmed' then return; end if;
    if v_seat.status <> 'invited' or v_seat.respond_by <= now() then perform private.fail('too_late'); end if;
    update public.meetup_members
    set status = 'confirmed', confirmed_at = now(),
        -- Saying yes on the last day counts as the reminder's answer too.
        reconfirmed_at = case when now() >= v_slot.reconfirm_from then now() end
    where meetup_id = p_meetup and profile_id = v_me;
    update public.profiles set priority = 0 where id = v_me;
  else
    if v_seat.status not in ('invited', 'confirmed', 'standby') then return; end if;
    update public.meetup_members set status = 'cancelled' where meetup_id = p_meetup and profile_id = v_me;
  end if;
  perform private.settle_meetup(p_meetup);
end $$;

create function public.reconfirm(p_meetup uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.meetup_members mm set reconfirmed_at = coalesce(mm.reconfirmed_at, now())
  from public.meetups m join public.slots s on s.id = m.slot_id
  where mm.meetup_id = p_meetup and mm.profile_id = private.me() and m.id = mm.meetup_id
    and m.status in ('inviting', 'confirmed') and mm.status = 'confirmed'
    and now() between s.reconfirm_from and s.reconfirm_by;
  if not found then perform private.fail('too_late'); end if;
end $$;

-- Chat ----------------------------------------------------------------------

create function private.has_blocked_term(p_body text) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from private.blocked_terms
    where ' ' || trim(regexp_replace(
      translate(lower(p_body), 'àâäéèêëîïôöùûüç', 'aaaeeeeiioouuuc'), '[^a-z0-9]+', ' ', 'g')) || ' '
      like '% ' || term || ' %');
$$;

-- The app picks the id, so sending the same message twice stores it once.
create function public.send_message(p_id uuid, p_meetup uuid, p_body text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_me uuid := private.me();
  v_hide boolean;
begin
  p_body := trim(p_body);
  if not private.can_chat(p_meetup, v_me) then perform private.fail('chat_closed'); end if;
  if char_length(p_body) not between 1 and 1000 then perform private.fail('bad_message'); end if;
  if (select count(*) from public.messages
      where profile_id = v_me and created_at > now() - interval '1 minute') >= 20 then
    perform private.fail('slow_down');
  end if;
  v_hide := private.has_blocked_term(p_body);
  insert into public.messages (id, meetup_id, profile_id, body, hidden_at)
  values (p_id, p_meetup, v_me, case when v_hide then '' else p_body end, case when v_hide then now() end)
  on conflict (id) do nothing;
  if found and v_hide then
    insert into private.hidden_messages (message_id, body) values (p_id, p_body);
  end if;
end $$;

-- After the meetup ----------------------------------------------------------

create function public.save_feedback(
  p_meetup uuid, p_came uuid[], p_see_again uuid[], p_again boolean, p_note text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_me uuid := private.me();
  v_others uuid[];
begin
  if not exists (
    select 1 from public.meetup_members mm join public.meetups m on m.id = mm.meetup_id
    where mm.meetup_id = p_meetup and mm.profile_id = v_me and m.status = 'completed'
      and mm.status in ('confirmed', 'attended', 'no_show')) then
    perform private.fail('no_feedback');
  end if;
  select coalesce(array_agg(profile_id), '{}') into v_others from public.meetup_members
  where meetup_id = p_meetup and profile_id <> v_me and status in ('confirmed', 'attended', 'no_show');
  if not (p_came <@ v_others and p_see_again <@ v_others) then perform private.fail('not_in_group'); end if;

  insert into public.attendance_votes (meetup_id, from_profile, about_profile, came)
  select p_meetup, v_me, o, o = any (p_came) from unnest(v_others) o
  on conflict (meetup_id, from_profile, about_profile) do update set came = excluded.came;
  insert into public.feedback (meetup_id, from_profile, to_profile, see_again)
  select p_meetup, v_me, o, o = any (p_see_again) from unnest(v_others) o
  on conflict (meetup_id, from_profile, to_profile) do update set see_again = excluded.see_again;
  insert into public.meet_again (meetup_id, profile_id, answer, note)
  values (p_meetup, v_me, p_again, trim(p_note))
  on conflict (meetup_id, profile_id) do update set answer = excluded.answer, note = excluded.note;
end $$;

-- A person marked absent can say it is wrong, once per meetup. A human can still look.
create function public.contest_no_show(p_meetup uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare v_me uuid := private.me();
begin
  update public.meetup_members set status = 'confirmed', contested_at = now()
  where meetup_id = p_meetup and profile_id = v_me and status = 'no_show';
  if found then update public.profiles set paused_until = null where id = v_me; end if;
end $$;

-- Safety --------------------------------------------------------------------

create function private.shared_group(a uuid, b uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.meetup_members x
    join public.meetup_members y on y.meetup_id = x.meetup_id
    join public.meetups m on m.id = x.meetup_id
    where x.profile_id = a and y.profile_id = b and a <> b
      and x.status <> 'standby' and y.status <> 'standby'
      and m.status in ('inviting', 'confirmed', 'completed', 'cancelled'));
$$;

-- Silent. The person who blocks also leaves any coming group the two share.
create function public.block_person(p_person uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_me uuid := private.me();
  r record;
begin
  if not private.shared_group(v_me, p_person) then perform private.fail('not_in_group'); end if;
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

create function public.unblock_person(p_person uuid) returns void
language sql security definer set search_path = '' as $$
  delete from public.blocks where from_profile = private.me() and to_profile = p_person;
$$;

create function public.get_blocked() returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'first_name', p.first_name) order by b.created_at), '[]')
  from public.blocks b join public.profiles p on p.id = b.to_profile
  where b.from_profile = private.me();
$$;

create function public.send_report(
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
  insert into public.reports (id, from_profile, about_profile, meetup_id, reason, details, message_copy)
  values (p_id, v_me, p_person, p_meetup, p_reason, trim(p_details), v_copy)
  on conflict (id) do nothing;
  if p_block and p_person is not null then perform public.block_person(p_person); end if;
end $$;

create function public.add_to_report(p_report uuid, p_text text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.reports
  set details = concat_ws(E'\n\n', nullif(details, ''), trim(p_text))
  where id = p_report and from_profile = private.me() and status <> 'closed';
  if not found then perform private.fail('report_closed'); end if;
end $$;

-- The name of the person reported is not sent back.
create function public.get_reports() returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', id, 'reason', reason, 'status', status, 'reply', reply, 'created_at', created_at)
    order by created_at desc), '[]')
  from public.reports where from_profile = private.me();
$$;

-- My data -------------------------------------------------------------------

create function public.export_my_data() returns jsonb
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
      from public.reports r where r.from_profile = auth.uid()));
$$;

-- Removes the sign-in and everything tied to it. Reports still being handled
-- stay without a name; closed reports written by the person go too.
create function public.delete_my_account() returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_me uuid := auth.uid();
  v_groups uuid[];
  v_group uuid;
begin
  if v_me is null then perform private.fail('no_profile'); end if;
  select array_agg(meetup_id) into v_groups from public.meetup_members
  where profile_id = v_me and status in ('invited', 'confirmed', 'standby');
  delete from public.reports where from_profile = v_me and status = 'closed';
  delete from public.signup_requests where email = (select lower(email) from auth.users where id = v_me);
  delete from auth.users where id = v_me;
  foreach v_group in array coalesce(v_groups, '{}') loop
    perform private.settle_meetup(v_group);
  end loop;
end $$;

-- Admin ---------------------------------------------------------------------
-- The admin page comes later. Two-step sign-in is required.

create function private.require_admin() returns void
language plpgsql stable security definer set search_path = '' as $$
begin
  if coalesce(auth.jwt() ->> 'aal', '') <> 'aal2'
     or not exists (select 1 from public.admins where user_id = auth.uid()) then
    perform private.fail('not_admin');
  end if;
end $$;

create function public.admin_approve_group(p_meetup uuid, p_place uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_admin();
  perform private.approve_group(p_meetup, p_place);
end $$;

create function public.admin_reject_group(p_meetup uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_admin();
  if not exists (select 1 from public.meetups where id = p_meetup and status = 'proposed') then
    perform private.fail('group_closed');
  end if;
  perform private.cancel_meetup(p_meetup);
end $$;

create function private.approve_group(p_meetup uuid, p_place uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.meetups m set status = 'approved', place_id = pl.id
  from public.places pl, public.slots s
  where m.id = p_meetup and m.status = 'proposed' and s.id = m.slot_id
    and pl.id = p_place and pl.city_id = s.city_id and pl.active and pl.checked_at is not null;
  if not found then perform private.fail('place_not_checked'); end if;
end $$;

-- Who can call what ---------------------------------------------------------

revoke execute on all functions in schema public from public, anon, authenticated;
revoke execute on all functions in schema private from public, anon, authenticated;
grant execute on function private.can_chat, private.is_blocked to authenticated;

grant execute on function public.is_university_email, public.request_signup_help to anon, authenticated;
grant execute on function
  public.save_profile, public.get_me, public.set_break, public.set_locale,
  public.get_week, public.save_choices, public.get_groups, public.respond, public.reconfirm,
  public.send_message, public.save_feedback, public.contest_no_show,
  public.block_person, public.unblock_person, public.get_blocked,
  public.send_report, public.add_to_report, public.get_reports,
  public.export_my_data, public.delete_my_account,
  public.admin_approve_group, public.admin_reject_group
to authenticated;
grant usage on schema public to supabase_auth_admin;
grant execute on function public.hook_before_user_created to supabase_auth_admin;
