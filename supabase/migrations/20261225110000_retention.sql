-- Deletes what nobody uses any more, as the plan and the privacy policy say.

-- Same as before, for any account.
create function private.delete_account(p_user uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_groups uuid[];
  v_group uuid;
begin
  select array_agg(meetup_id) into v_groups from public.meetup_members
  where profile_id = p_user and status in ('invited', 'confirmed', 'standby');
  delete from public.reports where from_profile = p_user and status = 'closed';
  delete from public.signup_requests where email = (select lower(email) from auth.users where id = p_user);
  delete from auth.users where id = p_user;
  foreach v_group in array coalesce(v_groups, '{}') loop
    perform private.settle_meetup(v_group);
  end loop;
end $$;

create or replace function public.delete_my_account() returns void
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then perform private.fail('no_profile'); end if;
  perform private.delete_account(auth.uid());
end $$;

create function private.forget_unused(p_now timestamptz default now()) returns void
language plpgsql security definer set search_path = '' as $$
declare v_user uuid;
begin
  -- Unused for 12 months, and warned at least 30 days ago. Without a working email
  -- service nobody is warned, so nobody is deleted. An open report waits for its answer.
  for v_user in
    select p.id from public.profiles p
    cross join lateral (select private.last_active(p.id) as at) l
    join private.emails e on e.user_id = p.id and e.kind = 'unused' and e.ref = extract(epoch from l.at)::bigint::text
    where l.at + interval '12 months' <= p_now and e.sent_at + interval '30 days' <= p_now
      and not exists (select 1 from public.admins a where a.user_id = p.id)
      and not exists (select 1 from public.reports r where p.id in (r.about_profile, r.from_profile) and r.status <> 'closed')
  loop
    perform private.delete_account(v_user);
  end loop;

  -- Someone who asked for a code and never finished signing up.
  delete from auth.users u
  where private.last_active(u.id) + interval '7 days' <= p_now
    and coalesce(greatest(u.confirmation_sent_at, u.recovery_sent_at), u.created_at) + interval '7 days' <= p_now
    and not exists (select 1 from public.profiles p where p.id = u.id)
    and not exists (select 1 from public.admins a where a.user_id = u.id);

  delete from public.signup_requests where created_at + interval '90 days' <= p_now;
end $$;
select cron.schedule('campus-forget-unused', '37 8 * * *', 'select private.forget_unused()');

-- As before, with the emails that were sent.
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
      from private.emails e where e.user_id = auth.uid()));
$$;

revoke execute on function private.delete_account, private.forget_unused from public, anon, authenticated;
