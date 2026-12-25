-- Tables and access rules.
-- Every table denies access by default. The app reads and writes through the
-- functions in the next migrations; chat messages are the only table it reads directly.

create schema if not exists private;
revoke all on schema private from public;

alter default privileges in schema public revoke all on tables from anon, authenticated;
alter default privileges in schema public revoke execute on functions from public, anon, authenticated;
alter default privileges revoke execute on functions from public;

-- Reference data ------------------------------------------------------------

create table public.cities (
  id text primary key,
  name text not null,
  time_zone text not null,
  status text not null default 'waitlist' check (status in ('waitlist', 'open')),
  opens_at_count int not null default 60 check (opens_at_count > 0)
);

create table public.universities (
  id text primary key,
  city_id text not null references public.cities,
  name text not null,
  short_name text not null,
  email_domains text[] not null check (cardinality(email_domains) > 0)
);

-- The weekly times of a city, in local time. isodow: 1 is Monday.
create table public.slot_templates (
  city_id text not null references public.cities on delete cascade,
  isodow int not null check (isodow between 1 and 7),
  starts time not null,
  ends time not null check (ends > starts),
  primary key (city_id, isodow, starts)
);

create table public.slots (
  id uuid primary key default gen_random_uuid(),
  city_id text not null references public.cities,
  starts_at timestamptz not null,
  ends_at timestamptz not null check (ends_at > starts_at),
  opens_at timestamptz not null,
  closes_at timestamptz not null check (closes_at < starts_at),
  invite_at timestamptz not null,
  reconfirm_from timestamptz not null,
  reconfirm_by timestamptz not null check (reconfirm_by < starts_at),
  matched_at timestamptz,
  unique (city_id, starts_at)
);

create table public.places (
  id uuid primary key default gen_random_uuid(),
  city_id text not null references public.cities,
  name text not null,
  address text not null,
  -- Shown in the invitation, before the exact place.
  area_fr text not null,
  area_en text not null,
  landmark_fr text not null default '',
  landmark_en text not null default '',
  activities text[] not null default '{}',
  -- A person visits a place before any group is sent there.
  checked_at timestamptz,
  checked_by text,
  active boolean not null default true
);

-- People --------------------------------------------------------------------

create table public.profiles (
  id uuid primary key references auth.users on delete cascade,
  first_name text not null check (char_length(first_name) between 1 and 30),
  university_id text not null references public.universities,
  languages text[] not null check (
    cardinality(languages) > 0 and languages <@ array['fr', 'en', 'es', 'ar', 'zh']),
  interests text[] not null default '{}' check (
    interests <@ array['coffee', 'study_food', 'board_games', 'sports', 'city']),
  locale text not null default 'fr' check (locale in ('fr', 'en')),
  term_confirmed_at timestamptz not null default now(),
  -- Chosen by the person.
  on_break boolean not null default false,
  -- Set after two no-shows.
  paused_until timestamptz,
  -- Goes up each week without a group.
  priority int not null default 0,
  created_at timestamptz not null default now()
);

create table public.private_preferences (
  profile_id uuid primary key references public.profiles on delete cascade,
  women_only boolean not null default false,
  consent_at timestamptz,
  check (not women_only or consent_at is not null)
);

create table public.consents (
  profile_id uuid not null references public.profiles on delete cascade,
  type text not null check (type in ('age_18', 'student', 'terms', 'matching', 'women_only')),
  text_version text not null,
  given_at timestamptz not null default now(),
  withdrawn_at timestamptz,
  primary key (profile_id, type, given_at)
);

-- People who cannot verify a university email yet.
create table public.signup_requests (
  id uuid primary key default gen_random_uuid(),
  email text not null,
  university text not null,
  kind text not null check (kind in ('no_email_yet', 'unknown_domain')),
  created_at timestamptz not null default now(),
  unique (email, kind)
);

-- Weekly loop ---------------------------------------------------------------

create table public.availabilities (
  profile_id uuid not null references public.profiles on delete cascade,
  slot_id uuid not null references public.slots on delete cascade,
  activities text[] not null default '{}' check (
    activities <@ array['coffee', 'board_games', 'study_food', 'walk']),
  status text not null default 'open' check (status in ('open', 'matched', 'standby', 'unmatched')),
  created_at timestamptz not null default now(),
  primary key (profile_id, slot_id)
);
create index on public.availabilities (slot_id);

create table public.meetups (
  id uuid primary key default gen_random_uuid(),
  slot_id uuid not null references public.slots,
  place_id uuid references public.places,
  language text not null,
  women_only boolean not null,
  activity text not null,
  -- proposed: waits for a human. approved: waits for the invitation time.
  status text not null default 'proposed' check (
    status in ('proposed', 'approved', 'inviting', 'confirmed', 'cancelled', 'completed')),
  previous_meetup_id uuid references public.meetups on delete set null,
  created_at timestamptz not null default now(),
  attendance_counted_at timestamptz,
  check (status in ('proposed', 'cancelled') or place_id is not null)
);
create index on public.meetups (slot_id);
create index on public.meetups (previous_meetup_id);

create table public.meetup_members (
  meetup_id uuid not null references public.meetups on delete cascade,
  profile_id uuid not null references public.profiles on delete cascade,
  -- expired: did not answer in time, which frees the seat without penalty.
  status text not null check (
    status in ('invited', 'standby', 'confirmed', 'cancelled', 'expired', 'attended', 'no_show')),
  respond_by timestamptz,
  confirmed_at timestamptz,
  reconfirmed_at timestamptz,
  contested_at timestamptz,
  created_at timestamptz not null default now(),
  primary key (meetup_id, profile_id)
);
create index on public.meetup_members (profile_id);

create table public.messages (
  id uuid primary key default gen_random_uuid(),
  meetup_id uuid not null references public.meetups on delete cascade,
  profile_id uuid not null references public.profiles on delete cascade,
  -- Empty while hidden. The original waits in private.hidden_messages.
  body text not null check (char_length(body) <= 1000),
  created_at timestamptz not null default now(),
  hidden_at timestamptz,
  check ((hidden_at is null) = (body <> ''))
);
create index on public.messages (meetup_id, created_at);
create index on public.messages (profile_id);

create table private.hidden_messages (
  message_id uuid primary key references public.messages on delete cascade,
  body text not null
);

create table private.blocked_terms (term text primary key);

-- After the meetup ----------------------------------------------------------

create table public.attendance_votes (
  meetup_id uuid not null references public.meetups on delete cascade,
  from_profile uuid not null references public.profiles on delete cascade,
  about_profile uuid not null references public.profiles on delete cascade,
  came boolean not null,
  primary key (meetup_id, from_profile, about_profile),
  check (from_profile <> about_profile)
);
create index on public.attendance_votes (about_profile);

create table public.feedback (
  meetup_id uuid not null references public.meetups on delete cascade,
  from_profile uuid not null references public.profiles on delete cascade,
  to_profile uuid not null references public.profiles on delete cascade,
  see_again boolean not null,
  created_at timestamptz not null default now(),
  primary key (meetup_id, from_profile, to_profile),
  check (from_profile <> to_profile)
);
create index on public.feedback (to_profile);

create table public.meet_again (
  meetup_id uuid not null references public.meetups on delete cascade,
  profile_id uuid not null references public.profiles on delete cascade,
  answer boolean not null,
  note text not null default '' check (char_length(note) <= 1000),
  created_at timestamptz not null default now(),
  primary key (meetup_id, profile_id)
);
create index on public.meet_again (profile_id);

-- Safety --------------------------------------------------------------------

create table public.blocks (
  from_profile uuid not null references public.profiles on delete cascade,
  to_profile uuid not null references public.profiles on delete cascade,
  created_at timestamptz not null default now(),
  primary key (from_profile, to_profile),
  check (from_profile <> to_profile)
);
create index on public.blocks (to_profile);

-- An open report outlives both accounts, so these references become null.
create table public.reports (
  id uuid primary key default gen_random_uuid(),
  from_profile uuid references public.profiles on delete set null,
  about_profile uuid references public.profiles on delete set null,
  meetup_id uuid references public.meetups on delete set null,
  reason text not null check (reason in (
    'harassment', 'dating_pressure', 'hate', 'threat', 'unsafe', 'fake_account', 'under_18', 'other')),
  details text not null default '' check (char_length(details) <= 4000),
  -- Copy of the reported message, because the chat is deleted after 30 days.
  message_copy text,
  status text not null default 'received' check (status in ('received', 'reading', 'closed')),
  reply text not null default '',
  first_reply_at timestamptz,
  created_at timestamptz not null default now()
);
create index on public.reports (from_profile);
create index on public.reports (about_profile);

create table public.admins (
  user_id uuid primary key references auth.users on delete cascade
);

-- Access --------------------------------------------------------------------

do $$
declare t text;
begin
  for t in select format('%I.%I', schemaname, tablename) from pg_tables
           where schemaname in ('public', 'private') loop
    execute format('alter table %s enable row level security', t);
    execute format('revoke all on %s from anon, authenticated', t);
  end loop;
end $$;

-- A chat can be read by people who hold a seat, once the group is confirmed,
-- until 30 days after the meetup.
create function private.can_chat(p_meetup uuid, p_profile uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1
    from public.meetup_members mm
    join public.meetups m on m.id = mm.meetup_id
    join public.slots s on s.id = m.slot_id
    where mm.meetup_id = p_meetup and mm.profile_id = p_profile
      and mm.status in ('confirmed', 'attended', 'no_show')
      and m.status in ('confirmed', 'completed')
      and now() < s.ends_at + interval '30 days');
$$;

create function private.is_blocked(a uuid, b uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.blocks
    where (from_profile, to_profile) in ((a, b), (b, a)));
$$;

grant usage on schema private to authenticated;
grant execute on function private.can_chat, private.is_blocked to authenticated;

grant select on public.messages to authenticated;
create policy "seat holders read their chat" on public.messages
  for select to authenticated
  using (
    private.can_chat(meetup_id, (select auth.uid()))
    and not private.is_blocked(profile_id, (select auth.uid())));

alter publication supabase_realtime add table public.messages;
