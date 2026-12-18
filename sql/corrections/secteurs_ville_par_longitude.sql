-- SPORTMAP – correction du 18/12/2026 : secteur des équipements Ville d'après la longitude
-- À exécuter dans Supabase > SQL Editor. Peut être relancée sans risque.
--   longitude > 3.881114  -> secteur « est »
--   longitude < 3.859413  -> secteur « ouest »
-- Les équipements Ville situés entre ces deux longitudes, ceux sans coordonnées et ceux de la Métropole ne sont pas modifiés.
-- Les changements sont enregistrés dans le registre des modifications (source SQL).

-- Aperçu (facultatif) : équipements qui vont changer de secteur
select code, nom, longitude, secteur as secteur_actuel,
       case when longitude > 3.881114 then 'est' else 'ouest' end as nouveau_secteur
  from public.sites
 where proprietaire = 'ville'
   and ((longitude > 3.881114 and secteur is distinct from 'est')
     or (longitude < 3.859413 and secteur is distinct from 'ouest'))
 order by 5, nom;

update public.sites set secteur = 'est'
 where proprietaire = 'ville' and longitude > 3.881114 and secteur is distinct from 'est';

update public.sites set secteur = 'ouest'
 where proprietaire = 'ville' and longitude < 3.859413 and secteur is distinct from 'ouest';

-- Contrôle : répartition des équipements Ville par secteur
select coalesce(secteur, '(aucun)') as secteur, count(*) as equipements,
       min(longitude) as longitude_min, max(longitude) as longitude_max
  from public.sites where proprietaire = 'ville'
 group by 1 order by 1;
