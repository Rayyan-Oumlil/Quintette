-- A suspension lasts even when the person deletes their account and joins again.
-- Only a scrambled copy of the address stays, for 24 months, as for a report. It is
-- made with a key kept in the vault, so the table alone does not give any address.

create table private.suspended_addresses (
  scrambled text primary key,
  suspended_at timestamptz not null,
  created_at timestamptz not null default now()
);
alter table private.suspended_addresses enable row level security;

select vault.create_secret(encode(extensions.gen_random_bytes(32), 'hex'), 'address_key');

create function private.scramble(p_email text) returns text
language sql stable security definer set search_path = '' as $$
  select encode(extensions.hmac(lower(p_email),
    (select decrypted_secret from vault.decrypted_secrets where name = 'address_key'), 'sha256'), 'hex');
$$;

-- On the account itself, so it also works when the team deletes one in the dashboard.
create function private.keep_suspension() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into private.suspended_addresses (scrambled, suspended_at)
  select private.scramble(old.email), p.suspended_at from public.profiles p
  where p.id = old.id and p.suspended_at is not null and old.email is not null
  on conflict (scrambled) do nothing;
  return old;
end $$;
create trigger keep_suspension before delete on auth.users for each row execute function private.keep_suspension();

-- The new profile starts suspended. Refusing the address before the code is typed
-- would tell anyone who tries it that this person was suspended.
create function private.restore_suspension() returns trigger
language plpgsql security definer set search_path = '' as $$
declare v_at timestamptz;
begin
  delete from private.suspended_addresses
  where scrambled = (select private.scramble(email) from auth.users where id = new.id)
  returning suspended_at into v_at;
  new.suspended_at := coalesce(v_at, new.suspended_at);
  return new;
end $$;
create trigger restore_suspension before insert on public.profiles
  for each row execute function private.restore_suspension();

create function private.forget_suspended_addresses(p_now timestamptz default now()) returns void
language sql security definer set search_path = '' as $$
  delete from private.suspended_addresses where created_at + interval '24 months' <= p_now;
$$;
select cron.schedule('campus-forget-suspended', '47 8 * * *', 'select private.forget_suspended_addresses()');

revoke all on private.suspended_addresses from public, anon, authenticated;
revoke execute on function private.scramble, private.keep_suspension, private.restore_suspension,
  private.forget_suspended_addresses from public, anon, authenticated;
