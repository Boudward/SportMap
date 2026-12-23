-- =====================================================================================
-- SPORTMAP – migration 1.18.0 -> 1.19.0 (23/12/2026) – motif de révocation « ni géré ni propriété de la collectivité »
-- À exécuter UNE fois dans Supabase > SQL Editor (après migration_1_18_0_data_es_suivi.sql). Peut être relancée.
-- Nouveau motif 'hors_collectivite' : l'équipement n'est ni géré ni possédé par la Ville ni par la Métropole.
-- =====================================================================================

alter table public.sites drop constraint if exists sites_motif_revocation_valeurs;
alter table public.sites add constraint sites_motif_revocation_valeurs
  check (motif_revocation in ('non_sportif','supprime','doublon','hors_collectivite'));
