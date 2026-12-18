-- =====================================================================================
-- SPORTMAP – migration 1.14.0 -> 1.15.0 (18/12/2026) – catégories Basket et Tennis
-- À exécuter UNE fois dans Supabase > SQL Editor (après migration_1_14_0_revocation_doublon.sql). Peut être relancée.
--
-- 1. Nouvelles catégories « basket » et « tennis ».
-- 2. Reclassement d'après la désignation, pour les équipements classés Autre ou Stade :
--      - « BASKET » dans la désignation                        -> basket
--      - « TENNIS » dans la désignation, sauf tennis de table  -> tennis
--    Les multisports / city-stades, gymnases, salles de sports, PEPS, piscines, boulodromes, tennis de table et agrès gardent leur catégorie
--    (ex. « PEPS TERRAIN BASKET 3X3 couvert » reste un PEPS).
--    Les changements sont enregistrés dans le registre des modifications (source SQL).
-- =====================================================================================

alter table public.sites drop constraint if exists sites_categorie_site_check;
alter table public.sites add constraint sites_categorie_site_check check (categorie_site in
  ('gymnase','salle_sports','stade','multisports','basket','tennis','peps','boulodrome','piscine','tennis_table','agres_fitness','autre'));

-- Aperçu (facultatif) : équipements qui vont changer de catégorie
select code, nom, categorie_site as categorie_actuelle,
       case when upper(nom) ~ 'BASKET' then 'basket' else 'tennis' end as nouvelle_categorie
  from public.sites
 where categorie_site in ('autre','stade')
   and ((upper(nom) ~ 'BASKET' and upper(nom) !~ '(CITY ?-? ?STADE|CITYSTADE|MULTI ?SPORT|AGORESPACE)')
        or (upper(nom) ~ '\mTENNIS\M' and upper(nom) !~ 'TENNIS\s*(DE\s+)?TABLE|PING'))
 order by 4, nom;

update public.sites set categorie_site = 'basket'
 where categorie_site in ('autre','stade')
   and upper(nom) ~ 'BASKET'
   and upper(nom) !~ '(CITY ?-? ?STADE|CITYSTADE|MULTI ?SPORT|AGORESPACE)';

update public.sites set categorie_site = 'tennis'
 where categorie_site in ('autre','stade')
   and upper(nom) ~ '\mTENNIS\M'
   and upper(nom) !~ 'TENNIS\s*(DE\s+)?TABLE|PING';

-- Contrôle
select categorie_site, code, nom from public.sites where categorie_site in ('basket','tennis') order by 1, nom;
