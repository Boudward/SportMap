-- INVENTAIRE DES SITES – migration 1.14.0 (18/12/2026) : nouveau motif de révocation « doublon »
-- À exécuter une fois dans Supabase > SQL Editor, après migration_1_13_0_suggestions.sql. Peut être relancée sans risque.

alter table public.sites drop constraint if exists sites_motif_revocation_valeurs;
alter table public.sites drop constraint if exists sites_motif_revocation_check;
alter table public.sites add constraint sites_motif_revocation_valeurs
  check (motif_revocation in ('non_sportif','supprime','doublon'));
comment on column public.sites.motif_revocation is 'non_sportif (équipement non sportif), supprime (équipement supprimé) ou doublon';

-- Doublon : code AS-Tech de l'équipement conservé (obligatoire avec le motif « doublon », effacé sinon).
-- Il doit désigner un autre équipement actif de l'inventaire.
alter table public.sites add column if not exists doublon_de text;
comment on column public.sites.doublon_de is 'Révocation pour doublon : code AS-Tech de l''équipement conservé';

create or replace function public.sites_doublon_controle() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.actif is distinct from false or new.motif_revocation is distinct from 'doublon' then
    new.doublon_de := null;
    return new;
  end if;
  new.doublon_de := nullif(trim(new.doublon_de), '');
  if new.doublon_de is null then raise exception 'sites_doublon_code'; end if;
  if new.doublon_de = new.code then raise exception 'sites_doublon_lui_meme'; end if;
  if not exists (select 1 from public.sites s where s.code = new.doublon_de and s.id <> new.id and s.actif) then
    raise exception 'sites_doublon_inconnu';
  end if;
  return new;
end $$;
-- Le nom fait passer ce contrôle après sites_avant_maj (les déclencheurs s'exécutent par ordre alphabétique).
drop trigger if exists sites_doublon_controle on public.sites;
create trigger sites_doublon_controle before insert or update on public.sites
  for each row execute function public.sites_doublon_controle();
