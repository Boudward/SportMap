-- =====================================================================================
-- SPORTMAP – migration 1.7.x -> 1.8.0 (16/12/2026) – catégorie Multisports / City-stade
-- À exécuter UNE fois dans Supabase > SQL Editor (après migration_1_6_0_categories.sql). Peut être relancée.
--
-- 1. Nouvelle catégorie « multisports » (Multisports / City-stade).
-- 2. Les équipements dont la désignation évoque un multisports ou un city-stade, classés « Autre » ou « Stade »
--    par l'import (« CITY STADE » contient « STADE »), y sont reclassés.
-- La catégorie « agres_fitness » garde son code ; elle s'affiche désormais « Agrès » dans l'appli.
-- =====================================================================================

alter table public.sites drop constraint if exists sites_categorie_site_check;
alter table public.sites add constraint sites_categorie_site_check check (categorie_site in
  ('gymnase','salle_sports','stade','multisports','peps','boulodrome','piscine','tennis_table','agres_fitness','autre'));

update public.sites set categorie_site = 'multisports'
 where categorie_site in ('autre','stade')
   and upper(nom) ~ '(CITY ?-? ?STADE|CITYSTADE|MULTI ?SPORT|AGORESPACE)';

-- Contrôle
select code, nom from public.sites where categorie_site = 'multisports' order by nom;
