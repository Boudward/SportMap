-- =====================================================================================
-- SPORTMAP – migration 1.3.1 -> 1.4.0 (15/12/2026) – registre des modifications
-- À exécuter UNE fois dans Supabase > SQL Editor (après migration_1_3_1_corrections.sql). Peut être relancée.
--
-- 1. sites_reference : photo de la base des sites au moment de l'exécution (point de départ, conservée telle quelle).
-- 2. modifications   : à partir de maintenant, chaque champ créé, modifié ou supprimé sur un site est enregistré
--                      sur une ligne : date et heure, code du bien, champ, ancienne et nouvelle valeur, auteur.
--                      La colonne reporte_le indique si la modification a été reportée dans AS-Tech.
--    L'enregistrement est fait par la base elle-même (déclencheur) : aucune modification ne peut lui échapper,
--    quelle que soit la façon dont elle est faite (appli, import CSV, requête SQL).
--    L'auteur est le compte connecté ; pour une requête SQL (import AS-Tech), la source est « sql ».
-- =====================================================================================

-- 1. Photo de la base de référence (une seule fois : si elle existe déjà, elle n'est pas remplacée)
create table if not exists public.sites_reference as
  select now() as date_reference, s.* from public.sites s where false;
insert into public.sites_reference
  select now(), s.* from public.sites s
   where not exists (select 1 from public.sites_reference);

-- 2. Registre des modifications
create table if not exists public.modifications (
  id bigint generated always as identity primary key,
  created_at timestamptz not null default now(),          -- horodatage
  site_id bigint,                                          -- pas de lien strict : la ligne reste si le site est supprimé
  code text,                                               -- code AS-Tech du bien
  designation text,
  action text not null check (action in ('creation','modification','suppression')),
  champ text,                                              -- nom de la colonne (vide pour une suppression)
  ancienne_valeur text,
  nouvelle_valeur text,
  auteur_id uuid,
  auteur text,                                             -- prénom et nom du modificateur
  source text not null default 'appli' check (source in ('appli','sql')),
  reporte_le timestamptz,                                  -- date du report dans AS-Tech (vide = à reporter)
  reporte_par text
);
create index if not exists modifications_date_idx on public.modifications (created_at desc);
create index if not exists modifications_code_idx on public.modifications (code);
create index if not exists modifications_a_reporter_idx on public.modifications (created_at) where reporte_le is null;

create or replace function public.sites_registre() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  o jsonb := case when tg_op <> 'INSERT' then to_jsonb(old) end;
  n jsonb := case when tg_op <> 'DELETE' then to_jsonb(new) end;
  r jsonb := coalesce(n, o);
  techniques text[] := array['id','created_at','updated_at','maj_par','maj_par_nom','verifie_par','verifie_par_nom','gps_releve_le'];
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

drop trigger if exists sites_registre on public.sites;
create trigger sites_registre after insert or update or delete on public.sites
  for each row execute function public.sites_registre();

-- 3. Droits : consultation et marquage « reporté dans AS-Tech » par l'admin et le responsable de service.
--    Personne ne peut écrire ni effacer une ligne du registre (seul le déclencheur y écrit).
alter table public.modifications   enable row level security;
alter table public.sites_reference enable row level security;
drop policy if exists modifications_lecture on public.modifications;
drop policy if exists sites_reference_lecture on public.sites_reference;
create policy modifications_lecture   on public.modifications   for select to authenticated using (public.est_staff());
create policy sites_reference_lecture on public.sites_reference for select to authenticated using (public.est_staff());
grant select on public.modifications, public.sites_reference to authenticated;
revoke insert, update, delete on public.modifications, public.sites_reference from authenticated, anon;

create or replace function public.marquer_reportees(p_ids bigint[]) returns integer
language plpgsql security definer set search_path = public as $$
declare n integer; a text;
begin
  if not public.est_staff() then raise exception 'permission denied'; end if;
  select nullif(trim(coalesce(prenom,'') || ' ' || coalesce(nom,'')), '') into a from public.profiles where id = auth.uid();
  update public.modifications set reporte_le = now(), reporte_par = a where id = any(p_ids) and reporte_le is null;
  get diagnostics n = row_count; return n;
end $$;
grant execute on function public.marquer_reportees(bigint[]) to authenticated;

-- Contrôle
select (select min(date_reference) from public.sites_reference) as date_reference,
       (select count(*) from public.sites_reference) as sites_photographies,
       (select count(*) from public.modifications) as modifications_enregistrees;
