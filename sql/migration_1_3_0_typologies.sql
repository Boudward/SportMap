-- =====================================================================================
-- SPORTMAP – migration 1.2.0 -> 1.3.0 (15/12/2026) – REQUÊTE 1 / 2
-- Liste des typologies, et la colonne « typologie » contient désormais le CODE AS-Tech (ex. TERR SPOR).
-- À exécuter UNE fois dans Supabase > SQL Editor, AVANT import_nonbati_2026_12_15.sql. Peut être relancée.
-- =====================================================================================

-- 1. Liste des typologies possibles (modifiable par l'administrateur)
create table if not exists public.typologies (
  code text primary key,
  designation text not null,
  ordre integer not null default 0
);
insert into public.typologies (code, designation, ordre) values
  ('ASSOC',     'LOCAL ASSOCIATIF',           1),
  ('LOCLOG',    'LOCAL LOGISTIQUE',           2),
  ('LOCSTO',    'LOCAL DE STOCKAGE',          3),
  ('PISCINE',   'PISCINE',                    4),
  ('SPORT',     'SALLE DE SPORT',             5),
  ('TERR SPOR', 'TERRAIN OU PLATEAU SPORTIF', 6),
  ('BOULODROME','BOULODROME',                 7),
  ('BUR',       'BUREAU',                     8),
  ('COMMERCE',  'LOCAL COMMERCIAL',           9),
  ('LOCTECH',   'LOCAL TECHNIQUE',           10),
  ('LOGEM',     'LOGEMENT',                  11),
  ('PARKING',   'PARKING',                   12),
  ('STAD',      'STADE',                     13)
on conflict (code) do update set designation = excluded.designation, ordre = excluded.ordre;

alter table public.typologies enable row level security;
drop policy if exists typologies_lecture on public.typologies;
drop policy if exists typologies_admin   on public.typologies;
create policy typologies_lecture on public.typologies for select to authenticated using (public.mon_role() is not null);
create policy typologies_admin   on public.typologies for all    to authenticated using (public.est_admin()) with check (public.est_admin());
grant select, insert, update, delete on public.typologies to authenticated;

-- 2. Données déjà importées (import AS-Tech du 14/12) : le code était rangé dans « usage » et le libellé
--    dans « typologie ». On range le code dans « typologie » et on vide « usage » (ses valeurs viendront plus tard).
update public.sites
   set typologie = usage, usage = null
 where code is not null and genre is not null and usage is not null;

comment on column public.sites.typologie is 'Code de typologie AS-Tech (table typologies)';
comment on column public.sites.usage     is 'Usage : liste de valeurs à définir';

-- Contrôle : sites dont la typologie n'est pas dans la liste
select s.typologie, count(*) as sites
  from public.sites s left join public.typologies t on t.code = s.typologie
 where t.code is null group by s.typologie order by 2 desc;
