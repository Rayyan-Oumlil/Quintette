-- Supabase's sign-in log can hold addresses, and never deletes anything by itself.
create function private.forget_sign_ins(p_now timestamptz default now()) returns void
language sql security definer set search_path = '' as $$
  delete from auth.audit_log_entries where created_at + interval '30 days' <= p_now;
$$;
select cron.schedule('campus-forget-sign-ins', '57 8 * * *', 'select private.forget_sign_ins()');

revoke execute on function private.forget_sign_ins from public, anon, authenticated;
