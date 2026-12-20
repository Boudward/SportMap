-- =====================================================================================
-- SPORTMAP – migration 1.16.0 -> 1.16.1 (20/12/2026) – protection des positions relevées
-- À exécuter UNE fois dans Supabase > SQL Editor (après migration_1_16_0_position_proposee.sql). Peut être relancée.
--
-- 1. La base refuse qu'une position proposée (OpenStreetMap, adresse) remplace une position relevée ou corrigée
--    dans l'appli : seule une position vide ou déjà proposée peut recevoir une proposition.
-- 2. Rattrapage : si une proposition a déjà écrasé une position que vous aviez relevée, on rétablit vos coordonnées,
--    la date du relevé et la précision, d'après le registre des modifications. L'équipement repasse en « ! ».
-- =====================================================================================

create or replace function public.sites_gps_source() returns trigger
language plpgsql set search_path = public as $$
begin
  if new.latitude is null or new.longitude is null then
    new.gps_source := null;
  elsif tg_op = 'UPDATE' and new.gps_source is not null and new.gps_source is distinct from old.gps_source
        and old.latitude is not null and old.longitude is not null and old.gps_source is null then
    raise exception 'sites_position_relevee';   -- une proposition ne remplace jamais une position relevée ou corrigée
  elsif tg_op = 'UPDATE' and (new.latitude is distinct from old.latitude or new.longitude is distinct from old.longitude)
        and new.gps_source is not distinct from old.gps_source then
    new.gps_source := null;   -- coordonnées changées sans nouvelle proposition : ce n'est plus une proposition
  end if;
  return new;
end $$;

-- Aperçu (facultatif) : positions relevées écrasées par une proposition, avec les valeurs qui vont être rétablies
with prop as (   -- dernière proposition enregistrée sur chaque site encore marqué « proposée »
  select distinct on (m.site_id) m.site_id, m.created_at
    from public.modifications m join public.sites s on s.id = m.site_id
   where m.champ = 'gps_source' and m.nouvelle_valeur in ('osm','adresse') and s.gps_source is not null
   order by m.site_id, m.created_at desc
), avant as (
  select p.site_id,
         max(m.ancienne_valeur) filter (where m.champ = 'latitude')      as latitude,
         max(m.ancienne_valeur) filter (where m.champ = 'longitude')     as longitude,
         max(m.ancienne_valeur) filter (where m.champ = 'gps_releve_le') as gps_releve_le,
         max(m.ancienne_valeur) filter (where m.champ = 'gps_precision') as gps_precision
    from prop p join public.modifications m on m.site_id = p.site_id and m.created_at = p.created_at
   group by p.site_id
)
select s.code, s.nom, a.latitude as latitude_retablie, a.longitude as longitude_retablie, a.gps_releve_le as releve_le
  from avant a join public.sites s on s.id = a.site_id
 where a.latitude is not null and a.longitude is not null
 order by s.nom;

with prop as (
  select distinct on (m.site_id) m.site_id, m.created_at
    from public.modifications m join public.sites s on s.id = m.site_id
   where m.champ = 'gps_source' and m.nouvelle_valeur in ('osm','adresse') and s.gps_source is not null
   order by m.site_id, m.created_at desc
), avant as (
  select p.site_id,
         max(m.ancienne_valeur) filter (where m.champ = 'latitude')      as latitude,
         max(m.ancienne_valeur) filter (where m.champ = 'longitude')     as longitude,
         max(m.ancienne_valeur) filter (where m.champ = 'gps_releve_le') as gps_releve_le,
         max(m.ancienne_valeur) filter (where m.champ = 'gps_precision') as gps_precision,
         bool_or(m.champ = 'gps_releve_le') as releve_change,
         bool_or(m.champ = 'gps_precision') as precision_change,
         min(p.created_at) as prop_le
    from prop p join public.modifications m on m.site_id = p.site_id and m.created_at = p.created_at
   group by p.site_id
)
update public.sites s
   set latitude      = a.latitude::double precision,
       longitude     = a.longitude::double precision,
       -- date du relevé : celle du registre si elle y figure, sinon celle de votre dernier déplacement avant la proposition
       gps_releve_le = coalesce(case when a.releve_change then a.gps_releve_le::timestamptz end,
                                (select max(m.created_at) from public.modifications m
                                  where m.site_id = s.id and m.champ = 'latitude' and m.created_at < a.prop_le),
                                a.prop_le),
       gps_precision = case when a.precision_change then a.gps_precision::integer else s.gps_precision end,
       gps_source    = null
  from avant a
 where s.id = a.site_id and a.latitude is not null and a.longitude is not null;
