-- =====================================================================================
-- SPORTMAP – migration 1.21.0 -> 1.22.0 (24/12/2026) – Data ES : corrections manuelles
-- À exécuter UNE fois dans Supabase > SQL Editor (après migration_1_21_0_quartiers.sql). Peut être relancée.
--
-- dataes_suivi.corrections : corrections saisies dans la fiche Data ES de l'appli, par champ
--   (ex. {"equip_nom":"Gymnase Camus","type_nom":"1901 – Salle multisports (gymnase)","coord":"43.610400, 3.880600"}).
--   Elles s'ajoutent aux corrections déduites de SportMap dans l'export des corrections à saisir.
-- La décision « supprimer » (révocation dans Data ES) peut désormais viser aussi un équipement rapproché.
-- =====================================================================================

alter table public.dataes_suivi add column if not exists corrections jsonb;
comment on column public.dataes_suivi.corrections is 'Corrections manuelles à saisir dans Data ES, par champ';
