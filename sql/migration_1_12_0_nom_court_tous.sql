-- =====================================================================================
-- SPORTMAP – migration 1.11.0 -> 1.12.0 (17/12/2026) – nom court modifiable par tous les profils sauf le superviseur
-- À exécuter UNE fois dans Supabase > SQL Editor (après migration_1_9_0_nom_court.sql). Peut être relancée.
--
-- * Nom court : modifiable par admin, responsable de service, référents techniques, référent comptable et référent marché.
--   Le référent comptable et le référent marché ne peuvent modifier QUE le nom court ; le superviseur reste en consultation.
-- * Parent : toujours réservé à l'admin.
-- =====================================================================================

drop policy if exists sites_modif on public.sites;
create policy sites_modif on public.sites for update to authenticated
  using (public.est_editeur() or public.mon_role() in ('referent_comptable','referent_marche'))
  with check (public.est_editeur() or public.mon_role() in ('referent_comptable','referent_marche'));

create or replace function public.sites_avant_maj() returns trigger
language plpgsql security definer set search_path = public as $$
declare k text[] := array['nom_court','fonction_comptable','sous_fonction','maj_par','maj_par_nom','updated_at'];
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
    if auth.uid() is not null and not public.est_admin() and new.parent is distinct from old.parent then
      raise exception 'sites_parent_admin';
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

-- Contrôle : politique de modification en place
select policyname, qual from pg_policies where tablename = 'sites' and policyname = 'sites_modif';
