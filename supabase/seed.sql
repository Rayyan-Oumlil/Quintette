-- Local development only: invented places and invented people. Never use real data here.
insert into public.places (city_id, name, address, area_fr, area_en, landmark_fr, landmark_en, activities, checked_at, checked_by) values
  ('montreal', 'Café Exemple', '1, rue de l’Exemple, Montréal', 'Un café près du métro', 'A café near the metro',
   'La table est au fond, à côté de la fenêtre.', 'The table is at the back, next to the window.', '{coffee,board_games,study_food}', now(), 'demo'),
  ('montreal', 'Parc Exemple', '2, rue de l’Exemple, Montréal', 'Un parc près du métro', 'A park near the metro',
   'On se retrouve à l’entrée principale.', 'Meet at the main entrance.', '{walk}', now(), 'demo');

insert into auth.users (instance_id, id, aud, role, email, email_confirmed_at, created_at, updated_at,
  confirmation_token, recovery_token, email_change, email_change_token_new)
select '00000000-0000-0000-0000-000000000000', ('00000000-0000-4000-8000-00000000000' || n)::uuid,
  'authenticated', 'authenticated', 'demo' || n || '@' || domain, now(), now(), now(), '', '', '', ''
from (values (1, 'umontreal.ca'), (2, 'mail.mcgill.ca'), (3, 'live.concordia.ca'), (4, 'ens.etsmtl.ca'), (5, 'umontreal.ca')) t (n, domain);

insert into public.profiles (id, first_name, university_id, languages, interests) values
  ('00000000-0000-4000-8000-000000000001', 'Inès', 'udem', '{fr,en}', '{coffee,city}'),
  ('00000000-0000-4000-8000-000000000002', 'Mateo', 'mcgill', '{fr,es}', '{coffee,sports}'),
  ('00000000-0000-4000-8000-000000000003', 'Aiko', 'concordia', '{fr,en}', '{board_games}'),
  ('00000000-0000-4000-8000-000000000004', 'Samuel', 'ets', '{fr}', '{board_games,coffee}'),
  ('00000000-0000-4000-8000-000000000005', 'Lina', 'udem', '{fr,ar}', '{study_food}');

select private.create_slots();
insert into public.availabilities (profile_id, slot_id, activities)
select p.id, s.id, '{coffee}' from public.profiles p, public.slots s;

-- Emails go to the local mailbox at http://127.0.0.1:54324.
select vault.create_secret('http://kong:8000/functions/v1/send-emails', 'send_emails_url');
select vault.create_secret('local-only', 'send_emails_key');
