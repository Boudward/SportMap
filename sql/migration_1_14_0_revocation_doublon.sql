-- INVENTAIRE DES SITES – migration 1.14.0 (18/12/2026) : nouveau motif de révocation « doublon »
-- À exécuter une fois dans Supabase > SQL Editor, après migration_1_13_0_suggestions.sql. Peut être relancée sans risque.

alter table public.sites drop constraint if exists sites_motif_revocation_valeurs;
alter table public.sites drop constraint if exists sites_motif_revocation_check;
alter table public.sites add constraint sites_motif_revocation_valeurs
  check (motif_revocation in ('non_sportif','supprime','doublon'));
comment on column public.sites.motif_revocation is 'non_sportif (équipement non sportif), supprime (équipement supprimé) ou doublon';
