-- =====================================================================================
-- SPORTMAP – correction ponctuelle (16/12/2026) : annuler la dernière modification de localisation du bien 1935
-- À exécuter dans Supabase > SQL Editor.
--
-- ÉTAPE 1 (lecture seule) : vérifier ce qui va être annulé. Exécutez d'abord ce bloc seul.
-- =====================================================================================
select m.created_at, m.champ, m.ancienne_valeur, m.nouvelle_valeur, m.auteur, m.reporte_le
  from public.modifications m
 where m.code = '1935' and m.champ in ('latitude','longitude','gps_precision')
 order by m.created_at desc, m.champ;

-- =====================================================================================
-- ÉTAPE 2 : annulation. Remet latitude, longitude et précision GPS aux valeurs d'avant la DERNIÈRE modification
-- de position (toutes les lignes enregistrées au même instant). Tout se fait d'un bloc.
-- Le registre garde la trace de l'erreur et de son annulation ; ces lignes sont marquées « Annulée (erreur de saisie) »
-- pour ne pas figurer dans les modifications à reporter dans AS-Tech.
-- =====================================================================================
begin;

create temp table annul on commit drop as
select m.* from public.modifications m
 where m.code = '1935' and m.champ in ('latitude','longitude','gps_precision')
   and m.created_at = (select max(created_at) from public.modifications
                        where code = '1935' and champ in ('latitude','longitude','gps_precision'));

update public.sites s set
  latitude      = case when exists (select 1 from annul where champ = 'latitude')
                       then (select ancienne_valeur::double precision from annul where champ = 'latitude') else s.latitude end,
  longitude     = case when exists (select 1 from annul where champ = 'longitude')
                       then (select ancienne_valeur::double precision from annul where champ = 'longitude') else s.longitude end,
  gps_precision = case when exists (select 1 from annul where champ = 'gps_precision')
                       then (select ancienne_valeur::integer from annul where champ = 'gps_precision') else s.gps_precision end,
  maj_par_nom   = 'Annulation (erreur de saisie)'
 where s.code = '1935' and exists (select 1 from annul);

update public.sites set gps_releve_le = null where code = '1935' and gps_precision is null;

-- l'erreur et son annulation ne sont pas à reporter dans AS-Tech
update public.modifications
   set reporte_le = now(), reporte_par = 'Annulée (erreur de saisie)'
 where code = '1935' and champ in ('latitude','longitude','gps_precision') and reporte_le is null
   and (id in (select id from annul) or created_at >= (select max(created_at) from annul));

commit;

-- Contrôle
select code, nom, latitude, longitude, gps_precision from public.sites where code = '1935';
