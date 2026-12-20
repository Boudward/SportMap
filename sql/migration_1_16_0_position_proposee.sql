-- =====================================================================================
-- SPORTMAP – migration 1.15.0 -> 1.16.0 (20/12/2026) – positions proposées
-- À exécuter UNE fois dans Supabase > SQL Editor (après migration_1_15_0_basket_tennis.sql). Peut être relancée.
--
-- gps_source indique qu'une position n'a pas été relevée sur place mais proposée automatiquement :
--   'osm'     : équipement trouvé par son nom dans OpenStreetMap
--   'adresse' : position de l'adresse (Base Adresse Nationale)
-- Elle s'efface d'elle-même dès que les coordonnées sont modifiées par ailleurs (relevé GPS, carte, saisie).
-- L'équipement reste marqué « ? » sur la carte tant qu'il n'est pas vérifié sur place.
-- =====================================================================================

alter table public.sites add column if not exists gps_source text;
alter table public.sites drop constraint if exists sites_gps_source_check;
alter table public.sites add constraint sites_gps_source_check check (gps_source in ('osm','adresse'));
comment on column public.sites.gps_source is 'Position proposée automatiquement (osm, adresse), à confirmer sur place ; vide si relevée ou saisie';

create or replace function public.sites_gps_source() returns trigger
language plpgsql set search_path = public as $$
begin
  if new.latitude is null or new.longitude is null then
    new.gps_source := null;
  elsif tg_op = 'UPDATE' and (new.latitude is distinct from old.latitude or new.longitude is distinct from old.longitude)
        and new.gps_source is not distinct from old.gps_source then
    new.gps_source := null;   -- coordonnées changées sans nouvelle proposition : ce n'est plus une proposition
  end if;
  return new;
end $$;
drop trigger if exists sites_gps_source on public.sites;
create trigger sites_gps_source before insert or update on public.sites
  for each row execute function public.sites_gps_source();

-- Positions déjà calculées depuis l'adresse par l'ancien bouton « Géocoder » (jamais relevées ni vérifiées sur place)
-- : on ne peut pas les distinguer avec certitude, elles ne sont donc pas marquées.
