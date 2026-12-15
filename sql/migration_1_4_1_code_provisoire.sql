-- =====================================================================================
-- SPORTMAP – migration 1.4.0 -> 1.4.1 (15/12/2026) – codes provisoires
-- À exécuter UNE fois dans Supabase > SQL Editor (après migration_1_4_0_registre.sql). Peut être relancée.
--
-- Un site créé dans l'appli ne reçoit pas de code AS-Tech : la base lui attribue un code provisoire
-- P001, P002, P003… (P = provisoire), impossible à confondre avec les codes AS-Tech (numériques).
-- Le code définitif est attribué par l'administrateur AS-Tech, puis saisi dans SportMap par l'admin
-- ou le responsable de service (le remplacement est enregistré dans le registre des modifications).
-- Règles appliquées par la base :
--  * création depuis l'appli par un référent : code provisoire, quel que soit le code saisi ;
--  * création par l'admin ou le responsable (ex. import CSV de données AS-Tech) : le code fourni est gardé,
--    code provisoire s'il est vide ;
--  * import par requête SQL : le code fourni est gardé, code provisoire s'il est vide ;
--  * changement de code : admin et responsable de service uniquement.
-- =====================================================================================

create sequence if not exists public.sites_code_provisoire_seq;

create or replace function public.sites_avant_maj() returns trigger
language plpgsql security definer set search_path = public as $$
declare k text[] := array['fonction_comptable','sous_fonction','maj_par','maj_par_nom','updated_at'];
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
    if auth.uid() is not null and new.actif is distinct from old.actif and not public.est_staff() then
      raise exception 'permission denied: activation du site';
    end if;
    if auth.uid() is not null and new.code is distinct from old.code and not public.est_staff() then
      raise exception 'sites_code_reserve';
    end if;
    if nullif(trim(new.code), '') is null then
      raise exception 'sites_code_obligatoire';
    end if;
  end if;
  return new;
end $$;

-- Sites déjà créés dans l'appli sans code : ils reçoivent un code provisoire
update public.sites set code = 'P' || lpad(nextval('public.sites_code_provisoire_seq')::text, 3, '0')
 where code is null or trim(code) = '';

-- Contrôle : sites à code provisoire (à faire coder par l'administrateur AS-Tech)
select code, nom, commune, created_at from public.sites where code ~ '^P[0-9]+$' order by code;
