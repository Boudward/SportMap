-- =====================================================================================
-- SPORTMAP – correction ponctuelle (16/12/2026) : suppression du bien P002, créé par erreur
-- À exécuter dans Supabase > SQL Editor.
--
-- ÉTAPE 1 (lecture seule) : vérifier qu'il s'agit bien du bien à supprimer. Exécutez d'abord ce bloc seul.
-- =====================================================================================
select s.code, s.nom, s.categorie_site, s.adresse, s.commune, s.latitude, s.longitude, s.created_at, s.maj_par_nom,
       (select count(*) from public.photos p where p.site_id = s.id) as photos
  from public.sites s where s.code = 'P002';

-- =====================================================================================
-- ÉTAPE 2 : suppression définitive (le bien et ses éventuelles photos). Tout se fait d'un bloc.
-- Le registre garde la trace de la création et de la suppression ; ces lignes sont marquées « Annulée (erreur de saisie) »
-- pour ne pas figurer dans les modifications à reporter dans AS-Tech.
-- =====================================================================================
begin;

delete from public.sites where code = 'P002';

update public.modifications
   set reporte_le = now(), reporte_par = 'Annulée (erreur de saisie)'
 where code = 'P002' and reporte_le is null;

commit;

-- Contrôle : aucune ligne attendue
select code, nom from public.sites where code = 'P002';
