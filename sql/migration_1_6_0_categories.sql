-- =====================================================================================
-- SPORTMAP – migration 1.5.0 -> 1.6.0 (16/12/2026) – catégories, champs retirés
-- À exécuter UNE fois dans Supabase > SQL Editor (après migration_1_5_0_revocation.sql). Peut être relancée.
--
-- 1. Trois catégories ajoutées : Piscine, Tennis de table, Agrès fitness. Les équipements classés « Autre »
--    dont la désignation (ou la typologie) correspond y sont reclassés ; les catégories choisies à la main ne bougent pas.
-- 2. Champs contact, téléphone et accès SUPPRIMÉS de la base (leurs valeurs passées restent dans le registre).
-- 3. Référence cadastrale et code AS-Tech : non modifiables depuis l'appli (seule une requête SQL peut les changer).
-- Les champs code postal, parent, genre, usage, fonction et sous-fonction comptables restent en base mais ne sont
-- plus affichés dans l'appli.
-- =====================================================================================

-- 1. Catégories
alter table public.sites drop constraint if exists sites_categorie_site_check;
alter table public.sites add constraint sites_categorie_site_check check (categorie_site in
  ('gymnase','salle_sports','stade','peps','boulodrome','piscine','tennis_table','agres_fitness','autre'));

update public.sites set categorie_site = 'tennis_table'
 where categorie_site = 'autre' and upper(nom) ~ '(TENNIS DE TABLE|PING)';
update public.sites set categorie_site = 'agres_fitness'
 where categorie_site = 'autre' and upper(nom) ~ '(STREET WORKOUT|FITNESS|AGRES|AGRÈS|CALISTH|PARCOURS SANTE|PARCOURS SPORTIF)';
update public.sites set categorie_site = 'piscine'
 where categorie_site = 'autre' and (upper(nom) ~ '\mPISCINE' or typologie = 'PISCINE');

-- 2. Champs supprimés
alter table public.sites drop column if exists contact_nom;
alter table public.sites drop column if exists contact_tel;
alter table public.sites drop column if exists acces;

-- 3. Référence cadastrale et code verrouillés pour l'appli
create or replace function public.sites_avant_maj() returns trigger
language plpgsql security definer set search_path = public as $$
declare k text[] := array['fonction_comptable','sous_fonction','maj_par','maj_par_nom','updated_at'];
        a text;
begin
  new.updated_at := now();
  if auth.uid() is not null then new.maj_par := auth.uid(); end if;
  if tg_op = 'INSERT' then
    new.code := nullif(trim(new.code), '');
    if new.code is null or (auth.uid() is not null and not public.est_staff()) then
      new.code := 'P' || lpad(nextval('public.sites_code_provisoire_seq')::text, 3, '0');
    end if;
  end if;
  if tg_op = 'UPDATE' then
    if auth.uid() is not null and not public.est_editeur() and (to_jsonb(new) - k) is distinct from (to_jsonb(old) - k) then
      raise exception 'sites_comptable_seul';
    end if;
    if auth.uid() is not null and new.code is distinct from old.code then
      raise exception 'sites_code_reserve';
    end if;
    if auth.uid() is not null and new.ref_cadastrale is distinct from old.ref_cadastrale then
      raise exception 'sites_cadastre_reserve';
    end if;
    if nullif(trim(new.code), '') is null then
      raise exception 'sites_code_obligatoire';
    end if;
    if new.actif is distinct from old.actif then
      if not new.actif then                                  -- révocation
        if new.motif_revocation is null then raise exception 'sites_revocation_motif'; end if;
        select nullif(trim(coalesce(prenom,'') || ' ' || coalesce(nom,'')), '') into a from public.profiles where id = auth.uid();
        new.revoque_le := now(); new.revoque_par_nom := coalesce(a, 'Requête SQL');
      else                                                   -- rétablissement
        if auth.uid() is not null and not public.est_staff() then raise exception 'sites_retablir_reserve'; end if;
        new.motif_revocation := null; new.revoque_le := null; new.revoque_par_nom := null;
      end if;
    end if;
  end if;
  return new;
end $$;

-- Contrôle : nombre d'équipements visibles par catégorie
select categorie_site, count(*) from public.sites where actif group by 1 order by 2 desc;
