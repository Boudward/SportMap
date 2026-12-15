-- =====================================================================================
-- SPORTMAP – corrections 1.3.1 (15/12/2026) – À EXÉCUTER EN DERNIER
-- Dans Supabase > SQL Editor, APRÈS migration_1_3_0_typologies.sql et import_nonbati_2026_12_15.sql,
-- que ces deux requêtes aient déjà été passées ou non (sans effet si tout est déjà en ordre). Peut être relancée.
-- =====================================================================================

-- 1. Typologies ajoutées à la liste (codes présents dans AS-Tech)
insert into public.typologies (code, designation, ordre) values
  ('BOULODROME','BOULODROME',7),('BUR','BUREAU',8),('COMMERCE','LOCAL COMMERCIAL',9),('LOCTECH','LOCAL TECHNIQUE',10),
  ('LOGEM','LOGEMENT',11),('PARKING','PARKING',12),('STAD','STADE',13)
on conflict (code) do update set designation = excluded.designation, ordre = excluded.ordre;

-- 2. Gestion : les équipements sans gestion sont gérés par la Ville (1579, 1634, 1653, 755) ; le champ redevient obligatoire
update public.sites set proprietaire = 'ville' where proprietaire is null;
alter table public.sites alter column proprietaire set default 'ville';
alter table public.sites alter column proprietaire set not null;

-- 3. Site 43812 : coordonnées erronées dans AS-Tech, supprimées
update public.sites set latitude = null, longitude = null, gps_precision = null, gps_releve_le = null where code = '43812';

-- Contrôles : typologies hors liste (attendu : aucune ligne), sites sans gestion (attendu : 0)
select s.typologie, count(*) from public.sites s left join public.typologies t on t.code = s.typologie
 where s.typologie is not null and t.code is null group by 1;
select count(*) as sites_sans_gestion from public.sites where proprietaire is null;
select code, nom, latitude, longitude from public.sites where code = '43812';
