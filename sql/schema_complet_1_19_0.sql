-- =====================================================================================
-- INVENTAIRE DES SITES – schéma complet 1.19.0 (23/12/2026) – avec base de référence et registre des modifications – champs du recensement AS-Tech, liste des typologies
-- Recrée TOUTE la base sur un projet Supabase vierge (à exécuter dans SQL Editor, d'un seul bloc).
-- Structure reprise de Stades 3M : profiles, demandes_compte, parametres, photos, photos_supprimees,
-- audit_log, fonction marquer_connexion, bucket privé « photos ».
-- Ne sert pas à mettre à jour une base en service.
-- =====================================================================================

-- ---------- Profils et demandes de compte ----------
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text, prenom text, nom text, societe text, fonction text,
  role text not null default 'superviseur'
       check (role in ('admin','responsable_service','referent_technique','referent_comptable','referent_marche','superviseur')),
  actif boolean not null default false,
  premiere_connexion_at timestamptz,
  derniere_connexion timestamptz,
  created_at timestamptz not null default now()
);

create table public.demandes_compte (
  id bigint generated always as identity primary key,
  nom text not null, prenom text not null, societe text, fonction text,
  email text not null,
  statut text not null default 'en_attente' check (statut in ('en_attente','approuvee','refusee')),
  role_prevu text,
  created_at timestamptz not null default now()
);

-- Rôle de l'utilisateur connecté (null si compte inactif ou inexistant)
create or replace function public.mon_role() returns text
language sql stable security definer set search_path = public as $$
  select role from public.profiles where id = auth.uid() and actif
$$;
create or replace function public.est_admin()   returns boolean language sql stable as $$ select coalesce(public.mon_role() = 'admin', false) $$;
create or replace function public.est_staff()   returns boolean language sql stable as $$ select coalesce(public.mon_role() in ('admin','responsable_service'), false) $$;
create or replace function public.est_editeur() returns boolean language sql stable as $$ select coalesce(public.mon_role() in ('admin','responsable_service','referent_technique'), false) $$;

-- Création automatique du profil quand l'administrateur invite une personne (Authentication > Users > Invite user) :
-- le rôle est repris de la demande de compte approuvée ; sans demande approuvée, le compte reste inactif.
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
declare v_id bigint; v_nom text; v_prenom text; v_soc text; v_fct text; v_role text;
begin
  select id, nom, prenom, societe, fonction, role_prevu into v_id, v_nom, v_prenom, v_soc, v_fct, v_role
    from public.demandes_compte where lower(email) = lower(new.email) and statut = 'approuvee'
    order by created_at desc limit 1;
  insert into public.profiles (id, email, nom, prenom, societe, fonction, role, actif)
  values (new.id, new.email, v_nom, v_prenom, v_soc, v_fct, coalesce(v_role, 'superviseur'), v_id is not null)
  on conflict (id) do nothing;
  return new;
end $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users for each row execute function public.handle_new_user();

create or replace function public.marquer_connexion() returns void
language sql security definer set search_path = public as $$
  update public.profiles set premiere_connexion_at = coalesce(premiere_connexion_at, now()), derniere_connexion = now() where id = auth.uid()
$$;

-- ---------- Paramètres ----------
create table public.parametres (cle text primary key, valeur text);
insert into public.parametres (cle, valeur) values ('photo_max_octets', '409600');

-- ---------- Typologies ----------
create table public.typologies (code text primary key, designation text not null, ordre integer not null default 0);
insert into public.typologies (code, designation, ordre) values
  ('ASSOC','LOCAL ASSOCIATIF',1),('LOCLOG','LOCAL LOGISTIQUE',2),('LOCSTO','LOCAL DE STOCKAGE',3),
  ('PISCINE','PISCINE',4),('SPORT','SALLE DE SPORT',5),('TERR SPOR','TERRAIN OU PLATEAU SPORTIF',6),
  ('BOULODROME','BOULODROME',7),('BUR','BUREAU',8),('COMMERCE','LOCAL COMMERCIAL',9),('LOCTECH','LOCAL TECHNIQUE',10),
  ('LOGEM','LOGEMENT',11),('PARKING','PARKING',12),('STAD','STADE',13);

-- ---------- Sites ----------
create table public.sites (
  id bigint generated always as identity primary key,
  code text unique,                      -- code AS-Tech, ou code provisoire P001… attribué par la base
  nom text not null,                     -- désignation
  nom_court text,                        -- nom court AS-Tech (modifiable par tous les profils sauf le superviseur)
  proprietaire text not null default 'ville' check (proprietaire in ('ville','metropole')),  -- gestion
  categorie_site text not null default 'autre' constraint sites_categorie_site_check check (categorie_site in ('gymnase','salle_sports','stade','multisports','basket','tennis','peps','boulodrome','piscine','tennis_table','agres_fitness','autre')),
  secteur text check (secteur in ('est','ouest')),
  numero text, adresse text, code_postal text, commune text,
  ref_cadastrale text, genre text,
  usage text,                            -- liste de valeurs à définir
  typologie text,                        -- code de la table typologies
  parent text,                           -- ensemble parent (AS-Tech)
  erp boolean not null default false,    -- établissement recevant du public
  latitude double precision check (latitude between -90 and 90),
  longitude double precision check (longitude between -180 and 180),
  gps_precision integer,                 -- précision du relevé GPS du smartphone (m) ; vide si saisi à la main ou calculé depuis l'adresse
  gps_releve_le timestamptz,
  fonction_comptable integer,
  sous_fonction integer,
  notes text,
  actif boolean not null default true,   -- faux = équipement révoqué (plus visible)
  motif_revocation text constraint sites_motif_revocation_valeurs check (motif_revocation in ('non_sportif','supprime','doublon','hors_collectivite')),
  revoque_le timestamptz, revoque_par_nom text,
  verifie_le timestamptz,                -- dernière vérification sur place
  verifie_par uuid references public.profiles(id) on delete set null,
  verifie_par_nom text,
  maj_par uuid references public.profiles(id) on delete set null,
  maj_par_nom text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint sites_gps_coherent check ((latitude is null) = (longitude is null)),
  constraint sites_revocation_motif check (actif or motif_revocation is not null)
);
create index sites_commune_idx on public.sites (commune);
create index sites_parent_idx on public.sites (parent);

-- Contrôles côté base : le référent comptable ne modifie que l'imputation ; seuls admin et responsable (dés)activent un site.
create sequence if not exists public.sites_code_provisoire_seq;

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

create trigger sites_avant_maj before insert or update on public.sites for each row execute function public.sites_avant_maj();

-- ---------- Photos (même principe que Stades 3M) ----------
create table public.photos (
  id bigint generated always as identity primary key,
  site_id bigint not null references public.sites(id) on delete cascade,
  chemin text not null unique,           -- chemin dans le bucket « photos » : s<site>/<uuid>.jpg
  taille_octets integer, largeur integer, hauteur integer,
  principale boolean not null default false,   -- photo d'illustration du site
  auteur_id uuid references public.profiles(id) on delete set null default auth.uid(),
  auteur text,
  created_at timestamptz not null default now()
);
create index photos_site_idx on public.photos (site_id);
create unique index photos_une_illustration on public.photos (site_id) where principale;

-- fichiers à effacer du stockage (effacement différé par l'application, comme dans Stades 3M)
create table public.photos_supprimees (chemin text primary key, created_at timestamptz not null default now());

create or replace function public.photos_controle() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    if (select count(*) from public.photos where site_id = new.site_id) >= 10 then raise exception 'Maximum 10 photos par site'; end if;
    return new;
  end if;
  insert into public.photos_supprimees (chemin) values (old.chemin) on conflict do nothing;
  return old;
end $$;
create trigger photos_avant_ajout before insert on public.photos for each row execute function public.photos_controle();
create trigger photos_apres_suppr after delete on public.photos for each row execute function public.photos_controle();

create or replace function public.photo_illustration(p_id bigint) returns void
language plpgsql security definer set search_path = public as $$
declare s bigint;
begin
  if not public.est_editeur() then raise exception 'permission denied'; end if;
  select site_id into s from public.photos where id = p_id;
  if s is null then raise exception 'Photo introuvable'; end if;
  update public.photos set principale = false where site_id = s and principale and id <> p_id;
  update public.photos set principale = true where id = p_id;
end $$;

-- ---------- Journal d'audit ----------
create table public.audit_log (
  id bigint generated always as identity primary key,
  created_at timestamptz not null default now(),
  auteur_id uuid, auteur text,
  table_nom text not null, objet_id text, libelle text,
  action text not null, detail jsonb
);
create index audit_log_date_idx on public.audit_log (created_at desc);

create or replace function public.audit() returns trigger
language plpgsql security definer set search_path = public as $$
declare o jsonb := case when tg_op <> 'INSERT' then to_jsonb(old) end;
        n jsonb := case when tg_op <> 'DELETE' then to_jsonb(new) end;
        d jsonb; k text; a text;
begin
  if tg_op = 'UPDATE' then
    d := '{}'::jsonb;
    for k in select jsonb_object_keys(n) loop
      if k not in ('updated_at','maj_par','maj_par_nom','derniere_connexion','premiere_connexion_at') and (n->k) is distinct from (o->k) then
        d := d || jsonb_build_object(k, jsonb_build_array(o->k, n->k));
      end if;
    end loop;
    if d = '{}'::jsonb then return new; end if;
  else d := coalesce(n, o); end if;
  select trim(coalesce(prenom,'') || ' ' || coalesce(nom,'')) into a from public.profiles where id = auth.uid();
  insert into public.audit_log (auteur_id, auteur, table_nom, objet_id, libelle, action, detail)
  values (auth.uid(), nullif(a,''), tg_table_name, coalesce(n,o)->>'id',
          coalesce(coalesce(n,o)->>'nom', coalesce(n,o)->>'email', 'site ' || (coalesce(n,o)->>'site_id')), tg_op, d);
  return coalesce(new, old);
end $$;
create trigger sites_audit    after insert or update or delete on public.sites    for each row execute function public.audit();
create trigger photos_audit   after insert or delete on public.photos             for each row execute function public.audit();
create trigger profiles_audit after update on public.profiles                     for each row execute function public.audit();

-- ---------- Droits (RLS) ----------
alter table public.profiles          enable row level security;
alter table public.demandes_compte   enable row level security;
alter table public.parametres        enable row level security;
alter table public.sites             enable row level security;
alter table public.photos            enable row level security;
alter table public.photos_supprimees enable row level security;
alter table public.audit_log         enable row level security;
alter table public.typologies        enable row level security;

create policy profiles_lecture on public.profiles for select to authenticated using (id = auth.uid() or public.mon_role() is not null);
create policy profiles_admin   on public.profiles for update to authenticated using (public.est_admin()) with check (public.est_admin());

create policy demandes_depot   on public.demandes_compte for insert to anon, authenticated with check (statut = 'en_attente' and role_prevu is null);
create policy demandes_admin_l on public.demandes_compte for select to authenticated using (public.est_admin());
create policy demandes_admin_m on public.demandes_compte for update to authenticated using (public.est_admin()) with check (public.est_admin());
create policy demandes_admin_s on public.demandes_compte for delete to authenticated using (public.est_admin());

create policy parametres_lecture on public.parametres for select to authenticated using (public.mon_role() is not null);
create policy parametres_ajout   on public.parametres for insert to authenticated with check (public.est_admin());
create policy parametres_modif   on public.parametres for update to authenticated using (public.est_admin()) with check (public.est_admin());

create policy sites_lecture on public.sites for select to authenticated using (public.mon_role() is not null);
create policy sites_ajout   on public.sites for insert to authenticated with check (public.est_editeur());
create policy sites_modif   on public.sites for update to authenticated
  using (public.est_editeur() or public.mon_role() in ('referent_comptable','referent_marche'))
  with check (public.est_editeur() or public.mon_role() in ('referent_comptable','referent_marche'));
create policy sites_suppr   on public.sites for delete to authenticated using (public.est_staff());

create policy photos_lecture on public.photos for select to authenticated using (public.mon_role() is not null);
create policy photos_ajout   on public.photos for insert to authenticated with check (public.est_editeur() and auteur_id = auth.uid());
create policy photos_suppr   on public.photos for delete to authenticated using (public.est_staff() or (public.est_editeur() and auteur_id = auth.uid()));

create policy phsup_ajout   on public.photos_supprimees for insert to authenticated with check (public.est_editeur());
create policy phsup_lecture on public.photos_supprimees for select to authenticated using (public.est_staff());
create policy phsup_suppr   on public.photos_supprimees for delete to authenticated using (public.est_staff());

create policy audit_lecture on public.audit_log for select to authenticated using (public.est_admin());

create policy typologies_lecture on public.typologies for select to authenticated using (public.mon_role() is not null);
create policy typologies_admin   on public.typologies for all    to authenticated using (public.est_admin()) with check (public.est_admin());

grant usage on schema public to anon, authenticated;
grant select, insert, update, delete on all tables in schema public to authenticated;
grant insert on public.demandes_compte to anon;
grant usage, select on all sequences in schema public to anon, authenticated;
grant execute on function public.marquer_connexion(), public.photo_illustration(bigint), public.mon_role(),
  public.est_admin(), public.est_staff(), public.est_editeur() to authenticated;

-- ---------- Stockage des photos : bucket privé « photos » (liens signés d'une heure) ----------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('photos', 'photos', false, 5242880, array['image/jpeg'])
on conflict (id) do nothing;
create policy photos_fichiers_lecture on storage.objects for select to authenticated using (bucket_id = 'photos' and public.mon_role() is not null);
create policy photos_fichiers_ajout   on storage.objects for insert to authenticated with check (bucket_id = 'photos' and public.est_editeur());
create policy photos_fichiers_suppr   on storage.objects for delete to authenticated using (bucket_id = 'photos' and public.est_staff());

-- ---------- Positions proposées (OpenStreetMap, adresse) ----------
alter table public.sites add column if not exists gps_source text;
alter table public.sites drop constraint if exists sites_gps_source_check;
alter table public.sites add constraint sites_gps_source_check check (gps_source in ('osm','adresse'));
comment on column public.sites.gps_source is 'Position proposée automatiquement (osm, adresse), à confirmer sur place ; vide si relevée ou saisie';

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
drop trigger if exists sites_gps_source on public.sites;
create trigger sites_gps_source before insert or update on public.sites
  for each row execute function public.sites_gps_source();


-- ---------- Data ES : copie des équipements et rapprochements ----------
create table if not exists public.dataes (
  equip_numero text primary key,              -- code national unique de l'équipement (ex. E034I341720001)
  inst_numero  text,                          -- code de l'installation
  equip_nom    text,
  inst_nom     text,
  type_nom     text,                          -- type d'équipement Data ES
  famille      text,                          -- famille d'équipements
  prop_type    text,                          -- type de propriétaire (Commune, Établissement public…)
  prop_nom     text,
  commune      text,
  code_insee   text,
  code_postal  text,
  adresse      text,
  latitude     double precision,
  longitude    double precision,
  acces_libre  text,
  maj_date     text,                          -- date de dernière mise à jour dans Data ES
  perimetre    text not null default 'autre' check (perimetre in ('ville','metropole','autre')),
  present      boolean not null default true, -- faux si l'équipement n'apparaît plus au dernier import
  importe_le   timestamptz not null default now(),
  brut         jsonb                          -- enregistrement complet tel que publié
);
create index if not exists dataes_perimetre_idx on public.dataes (perimetre);

create table if not exists public.site_dataes (
  site_id      bigint not null references public.sites(id) on delete cascade,
  equip_numero text   not null,
  valide_le    timestamptz not null default now(),
  valide_par   uuid default auth.uid(),
  valide_par_nom text,
  primary key (site_id, equip_numero)
);
create index if not exists site_dataes_equip_idx on public.site_dataes (equip_numero);

alter table public.dataes enable row level security;
alter table public.site_dataes enable row level security;
drop policy if exists dataes_lecture on public.dataes;
drop policy if exists dataes_ecriture on public.dataes;
drop policy if exists site_dataes_lecture on public.site_dataes;
drop policy if exists site_dataes_ecriture on public.site_dataes;
create policy dataes_lecture  on public.dataes for select to authenticated using (public.mon_role() is not null);
create policy dataes_ecriture on public.dataes for all    to authenticated using (public.est_staff()) with check (public.est_staff());
create policy site_dataes_lecture  on public.site_dataes for select to authenticated using (public.mon_role() is not null);
create policy site_dataes_ecriture on public.site_dataes for all    to authenticated using (public.est_staff()) with check (public.est_staff());
grant select, insert, update, delete on public.dataes, public.site_dataes to authenticated;
revoke all on public.dataes, public.site_dataes from anon;

-- ---------- Data ES : décisions et suivi de la saisie ----------
create table if not exists public.dataes_suivi (
  cle          text primary key,
  decision     text check (decision in ('supprimer','conserver','ne_pas_creer')),
  motif        text,
  saisie_le    timestamptz,
  saisie_sig   text,
  maj_le       timestamptz not null default now(),
  maj_par      uuid default auth.uid(),
  maj_par_nom  text,
  constraint dataes_suivi_motif check (decision is distinct from 'supprimer' or length(trim(coalesce(motif,''))) > 0)
);

alter table public.dataes_suivi enable row level security;
drop policy if exists dataes_suivi_lecture on public.dataes_suivi;
drop policy if exists dataes_suivi_ecriture on public.dataes_suivi;
create policy dataes_suivi_lecture  on public.dataes_suivi for select to authenticated using (public.mon_role() is not null);
create policy dataes_suivi_ecriture on public.dataes_suivi for all    to authenticated using (public.est_staff()) with check (public.est_staff());
grant select, insert, update, delete on public.dataes_suivi to authenticated;
revoke all on public.dataes_suivi from anon;

-- ---------- Révocation pour doublon ----------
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

-- ---------- Base de référence et registre des modifications (à reporter dans AS-Tech) ----------
-- Sur une base neuve, la base de référence est vide : elle se remplit en relançant migration_1_4_0_registre.sql
-- une fois les sites importés.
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


-- ---------- Premier administrateur ----------
-- 1) Invitez-vous dans Authentication > Users > Invite user, choisissez votre mot de passe via le lien reçu ;

-- ---------- Problèmes et suggestions (bouton ampoule) : envoi par tout utilisateur actif, consultation et traitement par l'admin ----------
create table if not exists public.suggestions (
  id bigint generated always as identity primary key,
  created_at timestamptz not null default now(),
  auteur_id uuid default auth.uid() references public.profiles(id) on delete set null,
  auteur_nom text,
  role text,
  type text not null default 'Amélioration' check (type in ('Amélioration','Problème rencontré','Nouvelle fonctionnalité')),
  titre text not null check (length(trim(titre)) > 0),
  texte text,
  priorite text not null default 'normale' check (priorite in ('haute','normale','basse')),
  traitee boolean not null default false
);
create index if not exists suggestions_date_idx on public.suggestions (created_at desc);

alter table public.suggestions enable row level security;
drop policy if exists suggestions_envoi   on public.suggestions;
drop policy if exists suggestions_lecture on public.suggestions;
drop policy if exists suggestions_modif   on public.suggestions;
drop policy if exists suggestions_suppr   on public.suggestions;
create policy suggestions_envoi   on public.suggestions for insert to authenticated
  with check (auteur_id = auth.uid() and public.mon_role() is not null);
create policy suggestions_lecture on public.suggestions for select to authenticated using (public.est_admin());
create policy suggestions_modif   on public.suggestions for update to authenticated using (public.est_admin()) with check (public.est_admin());
create policy suggestions_suppr   on public.suggestions for delete to authenticated using (public.est_admin());
grant select, insert, update, delete on public.suggestions to authenticated;
revoke all on public.suggestions from anon;

-- 2) puis exécutez (en remplaçant l'adresse) :
-- update public.profiles set role = 'admin', actif = true, prenom = 'Prénom', nom = 'Nom' where email = 'vous@exemple.fr';
