-- =====================================================================================
-- SPORTMAP – migration 1.17.x -> 1.18.0 (22/12/2026) – Data ES, étape 2 : base corrigée et suivi de la saisie
-- À exécuter UNE fois dans Supabase > SQL Editor (après migration_1_17_0_data_es.sql). Peut être relancée.
--
-- dataes_suivi : une ligne par équipement Data ES ('E…') ou par équipement SportMap à déclarer ('S' + id), avec
--   decision : choix fait pour un cas à trancher
--              'supprimer'    équipement Data ES à supprimer (motif obligatoire)
--              'conserver'    équipement Data ES à garder tel quel même sans équivalent SportMap
--              'ne_pas_creer' équipement SportMap à ne pas déclarer dans Data ES
--   saisie_le / saisie_sig : date à laquelle la correction a été saisie dans Data ES, et la correction saisie
--              (si la correction change ensuite, elle redevient « à saisir »)
-- Lecture : tout utilisateur actif. Écriture : administrateur et responsable de service.
-- =====================================================================================

create table if not exists public.dataes_suivi (
  cle          text primary key,
  decision     text check (decision in ('supprimer','conserver','ne_pas_creer')),
  motif        text,
  saisie_le    timestamptz,
  saisie_sig   text,
  maj_le       timestamptz not null default now(),
  maj_par      uuid default auth.uid(),
  maj_par_nom  text,
  constraint dataes_suivi_motif check (decision is distinct from 'supprimer' or length(trim(coalesce(motif,''))) > 0)
);

alter table public.dataes_suivi enable row level security;
drop policy if exists dataes_suivi_lecture on public.dataes_suivi;
drop policy if exists dataes_suivi_ecriture on public.dataes_suivi;
create policy dataes_suivi_lecture  on public.dataes_suivi for select to authenticated using (public.mon_role() is not null);
create policy dataes_suivi_ecriture on public.dataes_suivi for all    to authenticated using (public.est_staff()) with check (public.est_staff());
grant select, insert, update, delete on public.dataes_suivi to authenticated;
revoke all on public.dataes_suivi from anon;
