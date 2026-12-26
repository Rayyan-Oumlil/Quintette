-- University email domains, checked against each university's own site.
-- The sources, and the universities still missing, are in supabase/university-domains.md.
--
-- Where students have a domain of their own, only that one is listed, which leaves
-- staff out. Where students and staff share one, nothing in the address tells them
-- apart, so the shared domain stays and the person confirms that they are a student.

-- Graduates move to an alumni address at some universities (alum.utoronto.ca).
create or replace function private.university_for(p_email text) returns text
language sql stable security definer set search_path = '' as $$
  select u.id from public.universities u, unnest(u.email_domains) d
  where split_part(p_email, '@', 1) not like '%+%'
    and split_part(lower(p_email), '@', 2) !~ '^(alum|alumni)\.'
    and (split_part(lower(p_email), '@', 2) = d or split_part(lower(p_email), '@', 2) like '%.' || d)
  limit 1;
$$;

insert into public.cities (id, name, time_zone) values
  ('sherbrooke', 'Sherbrooke', 'America/Toronto'),
  ('trois-rivieres', 'Trois-Rivières', 'America/Toronto'),
  ('saguenay', 'Saguenay', 'America/Toronto'),
  ('rimouski', 'Rimouski', 'America/Toronto'),
  ('rouyn-noranda', 'Rouyn-Noranda', 'America/Toronto'),
  ('kingston', 'Kingston', 'America/Toronto'),
  ('hamilton', 'Hamilton', 'America/Toronto'),
  ('waterloo', 'Waterloo', 'America/Toronto'),
  ('london', 'London', 'America/Toronto'),
  ('guelph', 'Guelph', 'America/Toronto'),
  ('windsor', 'Windsor', 'America/Toronto'),
  ('st-catharines', 'St. Catharines', 'America/Toronto'),
  ('peterborough', 'Peterborough', 'America/Toronto'),
  ('oshawa', 'Oshawa', 'America/Toronto'),
  ('thunder-bay', 'Thunder Bay', 'America/Toronto'),
  ('sudbury', 'Sudbury', 'America/Toronto'),
  ('north-bay', 'North Bay', 'America/Toronto'),
  ('sault-ste-marie', 'Sault Ste. Marie', 'America/Toronto'),
  ('hearst', 'Hearst', 'America/Toronto'),
  ('winnipeg', 'Winnipeg', 'America/Winnipeg'),
  ('brandon', 'Brandon', 'America/Winnipeg'),
  ('the-pas', 'The Pas', 'America/Winnipeg'),
  ('regina', 'Regina', 'America/Regina'),
  ('saskatoon', 'Saskatoon', 'America/Regina'),
  ('edmonton', 'Edmonton', 'America/Edmonton'),
  ('calgary', 'Calgary', 'America/Edmonton'),
  ('lethbridge', 'Lethbridge', 'America/Edmonton'),
  ('victoria', 'Victoria', 'America/Vancouver'),
  ('kamloops', 'Kamloops', 'America/Vancouver'),
  ('nanaimo', 'Nanaimo', 'America/Vancouver'),
  ('abbotsford', 'Abbotsford', 'America/Vancouver'),
  ('prince-george', 'Prince George', 'America/Vancouver'),
  ('whitehorse', 'Whitehorse', 'America/Whitehorse'),
  ('moncton', 'Moncton', 'America/Moncton'),
  ('fredericton', 'Fredericton', 'America/Moncton'),
  ('sackville', 'Sackville', 'America/Moncton'),
  ('charlottetown', 'Charlottetown', 'America/Halifax'),
  ('wolfville', 'Wolfville', 'America/Halifax'),
  ('antigonish', 'Antigonish', 'America/Halifax'),
  ('sydney', 'Sydney', 'America/Halifax'),
  ('pointe-de-leglise', 'Pointe-de-l’Église', 'America/Halifax'),
  ('st-johns', 'St. John’s', 'America/St_Johns');

-- Students have their own domain here.
update public.universities u set email_domains = d.email_domains
from (values
  ('mcgill', '{mail.mcgill.ca}'::text[]),
  ('concordia', '{live.concordia.ca,mail.concordia.ca}'::text[]),
  ('uqam', '{courrier.uqam.ca}'::text[]),
  ('ets', '{ens.etsmtl.ca}'::text[]),
  ('carleton', '{cmail.carleton.ca}'::text[]),
  ('uoft', '{mail.utoronto.ca}'::text[]),
  ('ubc', '{student.ubc.ca}'::text[])
) d (id, email_domains) where u.id = d.id;

insert into public.universities (id, city_id, name, short_name, email_domains) values
  ('inrs', 'montreal', 'Institut national de la recherche scientifique', 'INRS', '{inrs.ca}'),
  ('enap', 'montreal', 'École nationale d’administration publique', 'ENAP', '{enap.ca}'),
  ('teluq', 'montreal', 'Université TÉLUQ', 'TÉLUQ', '{univ.teluq.ca}'),
  ('sherbrooke', 'sherbrooke', 'Université de Sherbrooke', 'Sherbrooke', '{usherbrooke.ca}'),
  ('bishops', 'sherbrooke', 'Université Bishop’s', 'Bishop’s', '{ubishops.ca}'),
  ('uqtr', 'trois-rivieres', 'Université du Québec à Trois-Rivières', 'UQTR', '{uqtr.ca}'),
  ('uqac', 'saguenay', 'Université du Québec à Chicoutimi', 'UQAC', '{etu.uqac.ca}'),
  ('uqar', 'rimouski', 'Université du Québec à Rimouski', 'UQAR', '{uqar.ca}'),
  ('uqat', 'rouyn-noranda', 'Université du Québec en Abitibi-Témiscamingue', 'UQAT', '{uqat.ca}'),
  ('uqo', 'ottawa', 'Université du Québec en Outaouais', 'UQO', '{uqo.ca}'),
  ('ocadu', 'toronto', 'Université de l’École d’art et de design de l’Ontario', 'OCAD U', '{ocadu.ca}'),
  ('uof', 'toronto', 'Université de l’Ontario français', 'UOF', '{uontario.ca}'),
  ('queens', 'kingston', 'Université Queen’s', 'Queen’s', '{queensu.ca}'),
  ('mcmaster', 'hamilton', 'Université McMaster', 'McMaster', '{mcmaster.ca}'),
  ('waterloo', 'waterloo', 'Université de Waterloo', 'Waterloo', '{uwaterloo.ca}'),
  ('laurier', 'waterloo', 'Université Wilfrid-Laurier', 'Laurier', '{mylaurier.ca}'),
  ('western', 'london', 'Université Western', 'Western', '{uwo.ca}'),
  ('guelph', 'guelph', 'Université de Guelph', 'Guelph', '{uoguelph.ca}'),
  ('windsor', 'windsor', 'Université de Windsor', 'Windsor', '{uwindsor.ca}'),
  ('brock', 'st-catharines', 'Université Brock', 'Brock', '{brocku.ca}'),
  ('trent', 'peterborough', 'Université Trent', 'Trent', '{trentu.ca}'),
  ('ontariotech', 'oshawa', 'Université Ontario Tech', 'Ontario Tech', '{ontariotechu.net}'),
  ('lakehead', 'thunder-bay', 'Université Lakehead', 'Lakehead', '{lakeheadu.ca}'),
  ('laurentian', 'sudbury', 'Université Laurentienne', 'Laurentienne', '{laurentian.ca}'),
  ('nipissing', 'north-bay', 'Université Nipissing', 'Nipissing', '{nipissingu.ca}'),
  ('algoma', 'sault-ste-marie', 'Université Algoma', 'Algoma', '{algomau.ca}'),
  ('hearst', 'hearst', 'Université de Hearst', 'Hearst', '{uhearst.ca}'),
  ('manitoba', 'winnipeg', 'Université du Manitoba', 'Manitoba', '{myumanitoba.ca}'),
  ('uwinnipeg', 'winnipeg', 'Université de Winnipeg', 'Winnipeg', '{uwinnipeg.ca}'),
  ('saint-boniface', 'winnipeg', 'Université de Saint-Boniface', 'Saint-Boniface', '{monusb.ca}'),
  ('brandon', 'brandon', 'Université de Brandon', 'Brandon', '{brandonu.ca}'),
  ('ucn', 'the-pas', 'University College of the North', 'UCN', '{ucn.ca}'),
  ('regina', 'regina', 'Université de Regina', 'Regina', '{uregina.ca}'),
  ('usask', 'saskatoon', 'Université de la Saskatchewan', 'USask', '{usask.ca}'),
  ('ualberta', 'edmonton', 'Université de l’Alberta', 'Alberta', '{ualberta.ca}'),
  ('macewan', 'edmonton', 'Université MacEwan', 'MacEwan', '{mymacewan.ca}'),
  ('kingsu', 'edmonton', 'The King’s University', 'King’s', '{lab.kingsu.ca}'),
  ('cue', 'edmonton', 'Université Concordia d’Edmonton', 'CUE', '{student.concordia.ab.ca}'),
  ('athabasca', 'edmonton', 'Université Athabasca', 'Athabasca', '{learn.athabascau.ca}'),
  ('ucalgary', 'calgary', 'Université de Calgary', 'Calgary', '{ucalgary.ca}'),
  ('mru', 'calgary', 'Université Mount Royal', 'Mount Royal', '{mtroyal.ca}'),
  ('auarts', 'calgary', 'Alberta University of the Arts', 'AUArts', '{auarts.ca}'),
  ('lethbridge', 'lethbridge', 'Université de Lethbridge', 'Lethbridge', '{uleth.ca}'),
  ('kpu', 'vancouver', 'Université polytechnique Kwantlen', 'KPU', '{student.kpu.ca}'),
  ('capilano', 'vancouver', 'Université Capilano', 'CapU', '{my.capilanou.ca}'),
  ('emilycarr', 'vancouver', 'Université d’art et de design Emily-Carr', 'Emily Carr', '{ecuad.ca}'),
  ('twu', 'vancouver', 'Trinity Western University', 'TWU', '{mytwu.ca}'),
  ('uvic', 'victoria', 'Université de Victoria', 'UVic', '{uvic.ca}'),
  ('royalroads', 'victoria', 'Université Royal Roads', 'Royal Roads', '{royalroads.ca}'),
  ('tru', 'kamloops', 'Université Thompson Rivers', 'TRU', '{mytru.ca}'),
  ('viu', 'nanaimo', 'Université de l’île de Vancouver', 'VIU', '{my.viu.ca}'),
  ('ufv', 'abbotsford', 'Université de la vallée du Fraser', 'UFV', '{student.ufv.ca}'),
  ('unbc', 'prince-george', 'Université du Nord de la Colombie-Britannique', 'UNBC', '{unbc.ca}'),
  ('yukon', 'whitehorse', 'Université du Yukon', 'YukonU', '{yukonu.ca}'),
  ('msvu', 'halifax', 'Université Mount Saint Vincent', 'MSVU', '{msvu.ca}'),
  ('nscad', 'halifax', 'Université NSCAD', 'NSCAD', '{nscad.ca}'),
  ('acadia', 'wolfville', 'Université Acadia', 'Acadia', '{acadiau.ca}'),
  ('stfx', 'antigonish', 'Université St. Francis Xavier', 'StFX', '{stfx.ca}'),
  ('cbu', 'sydney', 'Université du Cap-Breton', 'CBU', '{cbu.ca}'),
  ('sainte-anne', 'pointe-de-leglise', 'Université Sainte-Anne', 'Sainte-Anne', '{usainteanne.ca}'),
  ('unb', 'fredericton', 'Université du Nouveau-Brunswick', 'UNB', '{unb.ca}'),
  ('stu', 'fredericton', 'Université St. Thomas', 'STU', '{stu.ca}'),
  ('moncton', 'moncton', 'Université de Moncton', 'UMoncton', '{umoncton.ca}'),
  ('mta', 'sackville', 'Université Mount Allison', 'Mount Allison', '{mta.ca}'),
  ('upei', 'charlottetown', 'Université de l’Île-du-Prince-Édouard', 'UPEI', '{upei.ca}'),
  ('memorial', 'st-johns', 'Université Memorial', 'Memorial', '{mun.ca}');
