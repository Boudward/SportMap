-- =====================================================================================
-- SPORTMAP – migration 1.16.1 -> 1.17.0 (20/12/2026) – Data ES, étape 1 : import et rapprochement
-- À exécuter UNE fois dans Supabase > SQL Editor (après migration_1_16_1_protection_positions.sql). Peut être relancée.
--
-- dataes       : copie des équipements Data ES (ministère des Sports) de Montpellier Méditerranée Métropole,
--                actualisée depuis l'appli (Paramètres > Data ES). perimetre : 'ville' (propriétaire Ville de Montpellier),
--                'metropole' (propriétaire Métropole, 31 communes), 'autre' (autres propriétaires, hors périmètre).
-- site_dataes  : rapprochements entre un équipement SportMap (AS-Tech) et un ou plusieurs équipements Data ES.
-- Lecture : tout utilisateur actif. Écriture : administrateur et responsable de service.
-- =====================================================================================

create table if not exists public.dataes (
  equip_numero text primary key,              -- code national unique de l'équipement (ex. E034I341720001)
  inst_numero  text,                          -- code de l'installation
  equip_nom    text,
  inst_nom     text,
  type_nom     text,                          -- type d'équipement Data ES
  famille      text,                          -- famille d'équipements
  prop_type    text,                          -- type de propriétaire (Commune, Établissement public…)
  prop_nom     text,
  commune      text,
  code_insee   text,
  code_postal  text,
  adresse      text,
  latitude     double precision,
  longitude    double precision,
  acces_libre  text,
  maj_date     text,                          -- date de dernière mise à jour dans Data ES
  perimetre    text not null default 'autre' check (perimetre in ('ville','metropole','autre')),
  present      boolean not null default true, -- faux si l'équipement n'apparaît plus au dernier import
  importe_le   timestamptz not null default now(),
  brut         jsonb                          -- enregistrement complet tel que publié
);
create index if not exists dataes_perimetre_idx on public.dataes (perimetre);

create table if not exists public.site_dataes (
  site_id      bigint not null references public.sites(id) on delete cascade,
  equip_numero text   not null,
  valide_le    timestamptz not null default now(),
  valide_par   uuid default auth.uid(),
  valide_par_nom text,
  primary key (site_id, equip_numero)
);
create index if not exists site_dataes_equip_idx on public.site_dataes (equip_numero);

alter table public.dataes enable row level security;
alter table public.site_dataes enable row level security;
drop policy if exists dataes_lecture on public.dataes;
drop policy if exists dataes_ecriture on public.dataes;
drop policy if exists site_dataes_lecture on public.site_dataes;
drop policy if exists site_dataes_ecriture on public.site_dataes;
create policy dataes_lecture  on public.dataes for select to authenticated using (public.mon_role() is not null);
create policy dataes_ecriture on public.dataes for all    to authenticated using (public.est_staff()) with check (public.est_staff());
create policy site_dataes_lecture  on public.site_dataes for select to authenticated using (public.mon_role() is not null);
create policy site_dataes_ecriture on public.site_dataes for all    to authenticated using (public.est_staff()) with check (public.est_staff());
grant select, insert, update, delete on public.dataes, public.site_dataes to authenticated;
revoke all on public.dataes, public.site_dataes from anon;
