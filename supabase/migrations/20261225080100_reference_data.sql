-- Montréal is the only open city. Email domains must be checked by hand
-- with each university before the beta; an unknown domain can ask for a check.

insert into public.cities (id, name, time_zone, status) values
  ('montreal', 'Montréal', 'America/Toronto', 'open'),
  ('quebec', 'Québec', 'America/Toronto', 'waitlist'),
  ('ottawa', 'Ottawa', 'America/Toronto', 'waitlist'),
  ('toronto', 'Toronto', 'America/Toronto', 'waitlist'),
  ('halifax', 'Halifax', 'America/Halifax', 'waitlist'),
  ('vancouver', 'Vancouver', 'America/Vancouver', 'waitlist');

insert into public.universities (id, city_id, name, short_name, email_domains) values
  ('udem', 'montreal', 'Université de Montréal', 'UdeM', '{umontreal.ca}'),
  ('mcgill', 'montreal', 'Université McGill', 'McGill', '{mcgill.ca}'),
  ('concordia', 'montreal', 'Université Concordia', 'Concordia', '{concordia.ca}'),
  ('uqam', 'montreal', 'Université du Québec à Montréal', 'UQAM', '{uqam.ca}'),
  ('ets', 'montreal', 'École de technologie supérieure', 'ÉTS', '{etsmtl.ca,etsmtl.net}'),
  ('poly', 'montreal', 'Polytechnique Montréal', 'Polytechnique', '{polymtl.ca}'),
  ('hec', 'montreal', 'HEC Montréal', 'HEC', '{hec.ca}'),
  ('laval', 'quebec', 'Université Laval', 'Laval', '{ulaval.ca}'),
  ('uottawa', 'ottawa', 'Université d’Ottawa', 'uOttawa', '{uottawa.ca}'),
  ('carleton', 'ottawa', 'Université Carleton', 'Carleton', '{carleton.ca}'),
  ('uoft', 'toronto', 'Université de Toronto', 'U of T', '{utoronto.ca}'),
  ('york', 'toronto', 'Université York', 'York', '{yorku.ca}'),
  ('tmu', 'toronto', 'Université métropolitaine de Toronto', 'TMU', '{torontomu.ca}'),
  ('dal', 'halifax', 'Université Dalhousie', 'Dalhousie', '{dal.ca}'),
  ('smu', 'halifax', 'Université Saint Mary’s', 'Saint Mary’s', '{smu.ca}'),
  ('ubc', 'vancouver', 'Université de la Colombie-Britannique', 'UBC', '{ubc.ca}'),
  ('sfu', 'vancouver', 'Université Simon Fraser', 'SFU', '{sfu.ca}');

insert into public.slot_templates (city_id, isodow, starts, ends) values
  ('montreal', 4, '17:30', '19:30'),
  ('montreal', 6, '14:00', '16:00');

-- A first word filter, in plain lower case without accents. Whole words only.
insert into private.blocked_terms (term) values
  ('kill yourself'), ('kys'), ('send nudes'), ('nudes'), ('whore'), ('slut'), ('bitch'),
  ('va te tuer'), ('suicide toi'), ('photos nues'), ('salope'), ('pute'), ('connasse');
