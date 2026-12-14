-- =====================================================================================
-- SPORTMAP – migration 1.0.0 -> 1.1.0 (14/12/2026) – REQUÊTE 1 / 2
-- Ajoute à la table « sites » les champs du recensement du patrimoine (export AS-Tech).
-- À exécuter UNE fois dans Supabase > SQL Editor, AVANT la requête d'import.
-- Sans risque : n'efface rien, peut être relancée.
--
-- Correspondance avec l'export AS-Tech :
--   Gestion (VILLE / METROPOLE)  -> proprietaire        (colonne existante : 'ville' / 'metropole', affichée « Gestion »)
--   Code                         -> code                (colonne existante, unique : clé de rapprochement des imports)
--   Désignation                  -> nom                 (colonne existante)
--   Numéro(s)                    -> numero              (nouvelle)
--   Adresse                      -> adresse             (colonne existante)
--   Ville                        -> commune             (colonne existante)
--   Référence cadastrale         -> ref_cadastrale      (nouvelle)
--   Genre                        -> genre               (nouvelle, valeur AS-Tech telle quelle, ex. « NB / NON BATI »)
--   Usage / Typologie            -> usage + typologie   (nouvelles ; AS-Tech les donne dans une seule colonne « code / libellé »)
--   Parent                       -> parent              (nouvelle, nom de l'ensemble parent)
--   ERP (1 / 0)                  -> erp                 (nouvelle, vrai / faux)
--   Latitude, Longitude          -> latitude, longitude (colonnes existantes)
-- =====================================================================================

alter table public.sites add column if not exists numero         text;     -- numéro(s) postal(aux), ex. « 542 » ou « 12-14 »
alter table public.sites add column if not exists ref_cadastrale text;     -- ex. « BV0156 BV0157 »
alter table public.sites add column if not exists genre          text;     -- ex. « NB / NON BATI », « ENSL / UNITE FONCTIONNELLE »
alter table public.sites add column if not exists usage          text;     -- ex. « TERR SPOR »
alter table public.sites add column if not exists typologie      text;     -- ex. « TERRAIN OU PLATEAU SPORTIF »
alter table public.sites add column if not exists parent         text;     -- ex. « AUGUSTE BROUSSONNET »
alter table public.sites add column if not exists erp            boolean not null default false;  -- établissement recevant du public

comment on column public.sites.proprietaire is 'Gestion : ville ou metropole (AS-Tech « Gestion »)';
comment on column public.sites.code         is 'Code unique AS-Tech (logiciel de référencement du patrimoine)';
comment on column public.sites.nom          is 'Désignation AS-Tech';
comment on column public.sites.commune      is 'Ville AS-Tech';

create index if not exists sites_parent_idx on public.sites (parent);

-- Contrôle : doit afficher les 7 nouvelles colonnes
select column_name, data_type from information_schema.columns
 where table_schema = 'public' and table_name = 'sites'
   and column_name in ('numero','ref_cadastrale','genre','usage','typologie','parent','erp')
 order by column_name;
