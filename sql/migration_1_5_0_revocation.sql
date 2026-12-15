-- =====================================================================================
-- SPORTMAP – migration 1.4.1 -> 1.5.0 (15/12/2026) – révocation des équipements, code non modifiable
-- À exécuter UNE fois dans Supabase > SQL Editor (après migration_1_4_1_code_provisoire.sql). Peut être relancée.
--
-- Révocation : un équipement n'est jamais supprimé de la base. Révoqué (actif = faux), il n'est plus visible
-- dans l'appli. Un motif est obligatoire : 'non_sportif' (équipement non sportif) ou 'supprime' (équipement supprimé).
--  * révoquer : admin, responsable de service, référent technique ;
--  * rétablir : admin et responsable de service ;
--  * la date et l'auteur de la révocation sont enregistrés, et la révocation figure dans le registre des modifications.
-- Code : il ne peut plus être modifié depuis l'appli, par personne. Seule une requête SQL (import AS-Tech)
-- peut remplacer un code provisoire P… par le code AS-Tech.
-- =====================================================================================

alter table public.sites add column if not exists motif_revocation text;
alter table public.sites add column if not exists revoque_le       timestamptz;
alter table public.sites add column if not exists revoque_par_nom  text;
alter table public.sites drop constraint if exists sites_motif_revocation_valeurs;
alter table public.sites add constraint sites_motif_revocation_valeurs check (motif_revocation in ('non_sportif','supprime'));
alter table public.sites drop constraint if exists sites_revocation_motif;
alter table public.sites add constraint sites_revocation_motif check (actif or motif_revocation is not null) not valid;
comment on column public.sites.actif            is 'Faux = équipement révoqué (plus visible dans l''appli)';
comment on column public.sites.motif_revocation is 'non_sportif (équipement non sportif) ou supprime (équipement supprimé)';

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

-- Registre : la date et l'auteur de la révocation ne sont pas enregistrés en double (le registre les a déjà)
create or replace function public.sites_registre() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  o jsonb := case when tg_op <> 'INSERT' then to_jsonb(old) end;
  n jsonb := case when tg_op <> 'DELETE' then to_jsonb(new) end;
  r jsonb := coalesce(n, o);
  techniques text[] := array['id','created_at','updated_at','maj_par','maj_par_nom','verifie_par','verifie_par_nom','gps_releve_le','revoque_le','revoque_par_nom'];
  k text; a text; src text := 'appli';
  act text := case tg_op when 'INSERT' then 'creation' when 'UPDATE' then 'modification' else 'suppression' end;
begin
  if auth.uid() is null then
    src := 'sql'; a := coalesce(r->>'maj_par_nom', 'Requête SQL');
  else
    select nullif(trim(coalesce(prenom,'') || ' ' || coalesce(nom,'')), '') into a from public.profiles where id = auth.uid();
    a := coalesce(a, (select email from public.profiles where id = auth.uid()));
  end if;

  if tg_op = 'DELETE' then
    insert into public.modifications (site_id, code, designation, action, champ, ancienne_valeur, nouvelle_valeur, auteur_id, auteur, source)
    values ((o->>'id')::bigint, o->>'code', o->>'nom', act, null, null, null, auth.uid(), a, src);
    return old;
  end if;

  for k in select jsonb_object_keys(n) loop
    continue when k = any(techniques);
    if tg_op = 'INSERT' then
      continue when n->k is null or n->k = 'null'::jsonb;
    elsif (n->k) is not distinct from (o->k) then
      continue;
    end if;
    insert into public.modifications (site_id, code, designation, action, champ, ancienne_valeur, nouvelle_valeur, auteur_id, auteur, source)
    values ((n->>'id')::bigint, n->>'code', n->>'nom', act, k, o->>k, n->>k, auth.uid(), a, src);
  end loop;
  return new;
end $$;


-- Contrôle : équipements révoqués
select code, nom, motif_revocation, revoque_le, revoque_par_nom from public.sites where not actif order by code;
