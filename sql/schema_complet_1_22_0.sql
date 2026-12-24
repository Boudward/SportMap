-- =====================================================================================
-- INVENTAIRE DES SITES – schéma complet 1.22.0 (24/12/2026) – avec base de référence et registre des modifications – champs du recensement AS-Tech, liste des typologies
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
  corrections  jsonb,                      -- corrections manuelles à saisir dans Data ES, par champ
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

-- ---------- Quartiers de Montpellier (calcul du quartier d'après la position) ----------
create table if not exists public.quartiers (
  nom  text primary key,
  lon_min double precision not null, lon_max double precision not null,   -- rectangle englobant (longitudes)
  lat_min double precision not null, lat_max double precision not null,   -- rectangle englobant (latitudes)
  xs   double precision[] not null,                                 -- longitudes du contour
  ys   double precision[] not null                                  -- latitudes du contour
);
alter table public.quartiers enable row level security;
drop policy if exists quartiers_lecture on public.quartiers;
create policy quartiers_lecture on public.quartiers for select to authenticated using (true);
grant select on public.quartiers to authenticated;
revoke all on public.quartiers from anon;

insert into public.quartiers (nom, lon_min, lon_max, lat_min, lat_max, xs, ys) values
  ('Hôpitaux-Facultés', 3.8271061, 3.8963911, 43.6206979, 43.653358,
   array[3.8271061,3.8272685,3.8272794,3.8273671,3.8274134,3.8275564,3.8275614,3.8276524,3.8276552,3.8276919,3.8277464,3.8277746,3.8277988,3.8278058,3.8278291,3.8278876,3.8279039,3.8279299,3.8279557,3.8279644,3.8280689,3.8283026,3.8286803,3.8288248,3.8293637,3.8295737,3.8299054,3.8300746,3.8301369,3.8303605,3.8306594,3.830791,3.830856,3.8308971,3.830975,3.8309965,3.8311277,3.8312051,3.8312201,3.8312878,3.8313124,3.8313341,3.8313348,3.8313314,3.8313048,3.8312495,3.831263,3.8313697,3.8314805,3.8316097,3.8318715,3.8320341,3.8321768,3.8322525,3.8322845,3.8323235,3.8324064,3.8325072,3.8326058,3.8327995,3.8328594,3.8329126,3.8330859,3.8333366,3.8335628,3.8339651,3.8341787,3.8342835,3.8343336,3.8344773,3.8347472,3.834924,3.8350354,3.8355405,3.8359166,3.8359533,3.8373807,3.8374539,3.8374981,3.8375196,3.8377382,3.8378264,3.8378811,3.8379056,3.8379828,3.8380046,3.8382088,3.8385823,3.8391366,3.8395221,3.8398135,3.8401605,3.8404505,3.8406551,3.8407531,3.8408616,3.8409542,3.841183,3.8413243,3.8414401,3.8416317,3.8416891,3.8418091,3.841858,3.8420039,3.8420121,3.8420209,3.8420328,3.8420439,3.8420733,3.8421226,3.8421741,3.8422739,3.8424433,3.8425635,3.8426385,3.8427354,3.842799,3.8428197,3.8428444,3.8428636,3.842888,3.8429443,3.8431289,3.8432288,3.8432964,3.843454,3.8435492,3.8437185,3.8437593,3.8437886,3.8439339,3.8440749,3.8440988,3.8443841,3.8445273,3.8452934,3.8453168,3.8453446,3.8454148,3.8455088,3.8455575,3.8455798,3.8457108,3.8457619,3.8458177,3.8460784,3.8460869,3.8461196,3.8462789,3.8464861,3.8467241,3.8469046,3.8470763,3.8471064,3.8473042,3.8474849,3.8475139,3.8475996,3.8478732,3.8480509,3.84844,3.8485322,3.8487934,3.8492211,3.8493345,3.8493587,3.849411,3.849521,3.8496194,3.8496428,3.8497008,3.8499076,3.8501195,3.8503927,3.8506479,3.8509056,3.8510225,3.8510679,3.8517829,3.8522307,3.8523641,3.8526475,3.85307,3.8531151,3.8532096,3.8533484,3.8537776,3.8538101,3.8541052,3.8541715,3.8543192,3.8543527,3.8544577,3.8545096,3.8545163,3.8545365,3.8545627,3.8546051,3.8546214,3.8547456,3.8548876,3.8553166,3.8553892,3.8555296,3.8557817,3.8558146,3.8560237,3.8561808,3.8562443,3.85627,3.8563157,3.8566168,3.8567995,3.8568609,3.8570111,3.8573464,3.8576112,3.8577506,3.8579227,3.8580436,3.858125,3.8582104,3.8583656,3.8585747,3.8587329,3.8588388,3.859166,3.8595034,3.8597105,3.8599572,3.8601198,3.8603985,3.860942,3.8610849,3.861856,3.8620662,3.8621417,3.8622889,3.8624365,3.8627476,3.8635615,3.8638023,3.8644423,3.864459,3.8645548,3.8646489,3.8647011,3.8649831,3.865224,3.8654866,3.8659913,3.8664947,3.8672147,3.8674204,3.8679772,3.8680506,3.8681367,3.869153,3.8692619,3.8693224,3.8694834,3.8697447,3.8699141,3.8699638,3.8702586,3.8706832,3.8716116,3.8719847,3.8720736,3.8721508,3.8723739,3.8724964,3.8726499,3.8727886,3.8728392,3.8729862,3.8731647,3.8731888,3.8732074,3.8738935,3.8747132,3.8748901,3.8750127,3.8751339,3.8752115,3.8753261,3.8753653,3.8758765,3.8760722,3.8761106,3.8766082,3.8770917,3.8771399,3.8772731,3.8774285,3.8774779,3.8786424,3.8788992,3.8789296,3.8790355,3.879167,3.8792927,3.8794108,3.8794467,3.8802057,3.8806244,3.8818094,3.8819408,3.8823641,3.8826252,3.8828866,3.8831706,3.8834866,3.8838639,3.8841881,3.8844886,3.884968,3.885186,3.8853698,3.8854352,3.8862772,3.8870207,3.8871402,3.8874,3.8879351,3.8879973,3.8880552,3.8881418,3.888599,3.8891417,3.8893149,3.8912967,3.8919362,3.8921089,3.8922903,3.8923245,3.8924437,3.8924723,3.8928455,3.8930857,3.8936183,3.8950114,3.8951009,3.895791,3.895936,3.8959497,3.8959789,3.8960199,3.8960487,3.8963911,3.8959529,3.8958854,3.8955771,3.8952898,3.8952332,3.895116,3.8949904,3.8948964,3.8948508,3.894662,3.8946123,3.8945391,3.8942947,3.894107,3.8938251,3.893642,3.8935578,3.8935373,3.8935192,3.8934853,3.8934744,3.8935012,3.8931509,3.8929095,3.892543,3.8924258,3.8922148,3.8921652,3.8919889,3.8913619,3.8905431,3.8898992,3.889636,3.8895765,3.8894833,3.889461,3.889435,3.8894328,3.8894378,3.8894678,3.8894995,3.8895547,3.8897078,3.8897892,3.8898825,3.8900334,3.8901271,3.8903125,3.8905487,3.890794,3.8908577,3.8911912,3.8913556,3.8917383,3.891929,3.8921432,3.892255,3.8924932,3.892667,3.89273,3.8929691,3.8930456,3.8932216,3.8933172,3.893343,3.8934226,3.8934478,3.8934447,3.8933825,3.8933564,3.893347,3.8933068,3.8931864,3.8931402,3.8929336,3.89283,3.8926408,3.8926157,3.8924441,3.8922941,3.8921637,3.8913719,3.8910328,3.8908772,3.8907116,3.8905246,3.8903421,3.8901075,3.8897899,3.8896437,3.8897698,3.8901373,3.8902591,3.8903566,3.8903754,3.8903619,3.8902666,3.8895998,3.8894619,3.8880345,3.8875841,3.8874363,3.8873307,3.8871204,3.8869299,3.8866808,3.8865754,3.8865411,3.886444,3.8863683,3.8864376,3.8862495,3.8860993,3.8859958,3.8857646,3.8853752,3.8851624,3.8840246,3.883296,3.8827825,3.8824078,3.8821845,3.8820458,3.8819518,3.881687,3.8809088,3.880851,3.8807303,3.880091,3.8797158,3.8790183,3.8787813,3.8786446,3.8781709,3.8780431,3.8779935,3.8769723,3.8765003,3.8762506,3.8761276,3.8759341,3.8757155,3.8753947,3.8752383,3.8751313,3.8750115,3.8748989,3.8747826,3.8746718,3.8745474,3.8744257,3.8742473,3.8741021,3.8739757,3.8738589,3.8735653,3.8733186,3.8730197,3.8727621,3.8726055,3.8718819,3.8717212,3.8715484,3.8710806,3.8709528,3.8705008,3.869483,3.8686098,3.8685544,3.867097,3.8662443,3.8659611,3.8657022,3.8643303,3.8642934,3.8638252,3.8636952,3.8636282,3.8635893,3.8634666,3.8633361,3.8632358,3.863021,3.8626858,3.8623088,3.8618645,3.8617213,3.8612525,3.861027,3.8608339,3.8606282,3.8604833,3.8600642,3.8596569,3.8593736,3.859229,3.8590739,3.8588706,3.8583093,3.8575691,3.8574063,3.8569625,3.8569068,3.8564,3.8562609,3.8561048,3.8560565,3.8554316,3.8550952,3.8550547,3.8548538,3.8548004,3.8547312,3.8546754,3.8538298,3.853068,3.8530253,3.852678,3.8523077,3.8522482,3.8522278,3.8521953,3.8521398,3.8521035,3.8520661,3.8520404,3.8520157,3.8519685,3.8519221,3.8518211,3.8516607,3.8514399,3.8512606,3.8510821,3.8508854,3.8505949,3.849828,3.8494019,3.8493065,3.8492752,3.8492497,3.8492281,3.8492127,3.8491942,3.8491777,3.8491628,3.8489776,3.8487912,3.8483261,3.8462192,3.8458933,3.8457774,3.8446927,3.844025,3.8428812,3.841208,3.8407876,3.8401551,3.8387565,3.8385716,3.8385354,3.8382396,3.8381486,3.8378777,3.8380602,3.8381623,3.8382112,3.8382204,3.8381987,3.8378914,3.8379035,3.8378871,3.8378434,3.8377452,3.8376933,3.8376649,3.8375657,3.8374747,3.8372654,3.8368616,3.8367929,3.8367402,3.8367098,3.8365904,3.8365617,3.836579,3.8366421,3.8366734,3.8367715,3.8368744,3.8368799,3.8366358,3.8363446,3.8359311,3.8356625,3.8356523,3.8356705,3.8358253,3.8358244,3.8355205,3.8356686,3.8357135,3.8357323,3.8357305,3.8357046,3.8356029,3.8355176,3.8355011,3.8355107,3.8356285,3.8356784,3.8356896,3.8356675,3.8355421,3.8355573,3.8356516,3.8356123,3.8353438,3.8326417,3.8324943,3.8317474,3.831017,3.8308565,3.8307059,3.8302019,3.8293875,3.8290898,3.82897,3.8289112,3.8288035,3.8287384,3.8286519,3.8279928,3.8279212,3.8280116,3.8284392,3.8285145,3.828625,3.8286724,3.8286928,3.8288096,3.8288666,3.8291465,3.8291695,3.8291069,3.8290737,3.8290438,3.8289571,3.8288721,3.8287815,3.8286002,3.8284659,3.8283406,3.8282482,3.8281809,3.8281174,3.8280607,3.8277307,3.8274668,3.8272611,3.8271841,3.8271061]::double precision[],
   array[43.6386837,43.6381509,43.6381158,43.6379907,43.6378628,43.6373959,43.6373711,43.6369283,43.6369155,43.6367492,43.6365017,43.6363735,43.6362384,43.6362001,43.63607,43.6358216,43.635752,43.6356766,43.6356013,43.6355834,43.6353705,43.6350747,43.6347271,43.634619,43.6342159,43.6340622,43.6337779,43.6335875,43.6335223,43.6332627,43.632843,43.6326363,43.6325341,43.6324451,43.6322765,43.6322301,43.631899,43.6316484,43.6315997,43.6313545,43.6312092,43.6309889,43.630956,43.6309164,43.6307699,43.630257,43.6300493,43.6300338,43.6300168,43.6299939,43.6299425,43.6298985,43.6298599,43.6298302,43.6298173,43.6297892,43.6297309,43.6296411,43.6295402,43.6293322,43.6292769,43.6292432,43.6291514,43.6290309,43.6289287,43.6286812,43.6285472,43.628482,43.6284508,43.6283807,43.6282715,43.6282045,43.628158,43.6279394,43.6278087,43.6277981,43.6273864,43.6273546,43.6273235,43.6272876,43.6268316,43.626664,43.626625,43.6266076,43.6265532,43.6265405,43.626358,43.6265716,43.626911,43.6271748,43.6273793,43.6276567,43.6279109,43.628103,43.6281964,43.6283001,43.6283947,43.6286576,43.628834,43.6289845,43.6293051,43.6294377,43.6297693,43.6299132,43.6303173,43.6303451,43.6303699,43.6304033,43.6304304,43.630503,43.6305903,43.6306516,43.630724,43.6307575,43.6307306,43.6307071,43.630657,43.6305975,43.6305749,43.6305481,43.6305276,43.6305016,43.6304357,43.6302118,43.6301475,43.6300773,43.6299163,43.6298532,43.6297411,43.6297123,43.6296917,43.6295873,43.6295148,43.6295021,43.6293502,43.6292729,43.6288593,43.6288467,43.6288317,43.6287818,43.6287069,43.6286705,43.6286557,43.6285495,43.6284986,43.6284384,43.628074,43.6280636,43.6280234,43.6278278,43.6276429,43.627484,43.6273752,43.6273024,43.6272896,43.6272054,43.6271199,43.6271062,43.6270658,43.6269431,43.6268527,43.6266543,43.6265936,43.6264214,43.6261107,43.626036,43.62602,43.6259855,43.6258953,43.625816,43.6257973,43.6257506,43.6255875,43.6254465,43.6252828,43.6251759,43.625068,43.625019,43.6250021,43.6247358,43.6245507,43.6244956,43.6243569,43.6241253,43.6240949,43.6240313,43.6239379,43.623649,43.6236248,43.6234043,43.6233266,43.6231531,43.6230985,43.6229268,43.6228198,43.6228033,43.6227532,43.6226885,43.6226133,43.6225846,43.6224477,43.6223451,43.6220614,43.6220178,43.6219336,43.6217747,43.6217542,43.6216115,43.621521,43.621481,43.6214637,43.6214328,43.6212449,43.6211604,43.6211348,43.6210647,43.6209195,43.6207817,43.6206979,43.6207289,43.6207882,43.6208566,43.6209362,43.6210911,43.6213056,43.6214595,43.6215568,43.6217965,43.6220604,43.6222213,43.6223872,43.6224858,43.6226785,43.6230569,43.6231486,43.6236961,43.623848,43.6239139,43.6240416,43.62415,43.624346,43.6248501,43.6250016,43.6254382,43.625449,43.6255091,43.6255729,43.6256111,43.6257936,43.6259373,43.6260661,43.6262776,43.6264058,43.6265488,43.6265789,43.6266634,43.6266708,43.6266832,43.626841,43.6268579,43.6268998,43.626926,43.626899,43.6268712,43.626873,43.6269002,43.6269298,43.6269792,43.6269978,43.6270317,43.6270354,43.6270411,43.6270419,43.6270404,43.6270297,43.6270258,43.6270075,43.6269882,43.6269851,43.6269827,43.6268949,43.6267591,43.6267287,43.6267064,43.6266784,43.6266605,43.6266341,43.6266237,43.6264879,43.6264333,43.6264231,43.6262841,43.6261487,43.6261352,43.6261009,43.6260645,43.6260513,43.6257417,43.6256742,43.6256662,43.6256384,43.6256274,43.6256259,43.6256383,43.6256423,43.6257273,43.6257776,43.6259463,43.6259683,43.6260443,43.6260873,43.6261282,43.6261619,43.6261943,43.6262325,43.6262587,43.6262693,43.6262708,43.6262404,43.6261223,43.6260705,43.6255658,43.6252386,43.625197,43.6251301,43.6250121,43.6250041,43.624994,43.6249755,43.6248779,43.6247621,43.6247012,43.6239434,43.6236823,43.6236448,43.623655,43.6236569,43.6236636,43.6236906,43.6240423,43.6242678,43.6247822,43.6261068,43.6261925,43.6268525,43.6269911,43.6270042,43.627032,43.6270712,43.6270988,43.6273678,43.6274425,43.6274388,43.627495,43.6275944,43.6276304,43.6277915,43.6279664,43.6281265,43.6282022,43.6285821,43.6286602,43.6287363,43.6289729,43.6292873,43.6295032,43.6298398,43.6300984,43.6304352,43.6308611,43.6312176,43.6314549,43.6320543,43.6324996,43.632701,43.6329907,43.633134,43.6335211,43.6335636,43.6336551,43.6337553,43.6337464,43.6337714,43.6337965,43.6338389,43.6339563,43.6340022,43.6341006,43.634182,43.6345687,43.6347142,43.6348053,43.6349645,43.6352544,43.6354014,43.6355355,43.6356563,43.6356847,43.6356939,43.635737,43.6358365,43.6358741,43.6363481,43.6365308,43.6369283,43.6371807,43.6374502,43.6375706,43.6377667,43.6378456,43.6378613,43.6378847,43.6379147,43.638048,43.638158,43.638203,43.638414,43.6385285,43.6386925,43.6391404,43.6393401,43.6395253,43.6398207,43.6404075,43.6406447,43.6410383,43.6411756,43.6414098,43.6414259,43.6414831,43.6415256,43.6415201,43.6413562,43.6412842,43.6412519,43.6412338,43.641246,43.6412881,43.6413414,43.6414351,43.6415998,43.6419457,43.6424258,43.6427011,43.6431442,43.643321,43.6434013,43.6435411,43.6439208,43.6439622,43.6440328,43.6440754,43.6440701,43.644032,43.6439952,43.6439471,43.6439076,43.6439446,43.6440479,43.6442419,43.6444631,43.6446808,43.6449529,43.6450478,43.6451598,43.6453554,43.6455666,43.6456246,43.6458343,43.6459439,43.6460541,43.6461374,43.6461957,43.6462613,43.6463487,43.6467971,43.6479459,43.6480216,43.6481261,43.6485675,43.6489171,43.6492629,43.649316,43.6493078,43.6491199,43.6490306,43.6490212,43.6490473,43.6490804,43.6490986,43.6491159,43.6491142,43.6490738,43.6488261,43.648716,43.6486542,43.6485943,43.6485457,43.648492,43.6484485,43.6484125,43.6483835,43.6483627,43.6483552,43.6483726,43.6483999,43.6485005,43.6485668,43.6485722,43.6485053,43.6484548,43.648144,43.6480838,43.6480351,43.6479428,43.647887,43.6478453,43.6477157,43.6477275,43.6477282,43.6491388,43.6499262,43.6500304,43.6501208,43.6503401,43.650321,43.6502017,43.6501687,43.6501638,43.650175,43.6502696,43.6503693,43.650432,43.6505449,43.6506838,43.650894,43.6513242,43.6514023,43.651719,43.6517965,43.6518508,43.6518833,43.6519062,43.6520259,43.6521567,43.6522564,43.652345,43.6524464,43.6526214,43.6529079,43.6532059,43.6532468,43.6533446,43.653358,43.6524064,43.6521477,43.6518841,43.6518241,43.6516882,43.65154,43.6515062,43.6511933,43.65113,43.6510837,43.6510616,43.6510116,43.650989,43.6509987,43.6513448,43.6516782,43.6517332,43.6517386,43.6517433,43.6517507,43.6517545,43.6517566,43.6517572,43.6517543,43.6517479,43.6517376,43.651686,43.6515957,43.6514741,43.6513726,43.6512639,43.6511226,43.6499408,43.6497996,43.6497401,43.6497392,43.6497307,43.6497196,43.6497102,43.6497019,43.6496876,43.6496717,43.6496493,43.6496403,43.649084,43.6485428,43.648967,43.6490025,43.6489891,43.6486772,43.6484375,43.6481483,43.6476587,43.6482615,43.6490502,43.650492,43.6504105,43.6503718,43.6501524,43.6501059,43.6499212,43.6497518,43.6496428,43.6494189,43.6490031,43.648922,43.6484455,43.6483233,43.6482729,43.6481928,43.6480362,43.6479394,43.6476961,43.6475024,43.6474433,43.647381,43.647087,43.6470229,43.6468982,43.6468325,43.6467283,43.6466604,43.646522,43.6463622,43.646277,43.6461051,43.6460063,43.6459656,43.6459247,43.6458485,43.6456706,43.645601,43.6455768,43.6454756,43.6451486,43.6451126,43.6448332,43.6446033,43.644481,43.6443589,43.6438249,43.643785,43.643718,43.6436363,43.6435308,43.6434803,43.6433585,43.6432492,43.6431885,43.6431335,43.6429567,43.6428464,43.6427365,43.6425485,43.6426441,43.6436266,43.6436342,43.6438197,43.6439496,43.6434372,43.6431491,43.6423733,43.6413165,43.6410215,43.6408559,43.6407351,43.6405138,43.6403244,43.6402727,43.6401939,43.6401433,43.6397796,43.6394435,43.6393911,43.6393808,43.6393562,43.6393453,43.6392857,43.6392562,43.6391077,43.6390487,43.6390062,43.6389864,43.6389652,43.6389216,43.6389765,43.6390349,43.639097,43.6391129,43.6391065,43.6390836,43.6390591,43.6390359,43.6390161,43.6388901,43.6387962,43.6387298,43.6387082,43.6386837]::double precision[]),
  ('Les Cévennes', 3.8161528, 3.8612022, 43.5912906, 43.6307575,
   array[3.8161528,3.8161538,3.8161779,3.8162512,3.8163049,3.816322,3.816346,3.8169196,3.8170688,3.8178861,3.8182963,3.8191357,3.8195035,3.8199135,3.820562,3.8211043,3.8216259,3.8218606,3.822285,3.8238137,3.8239384,3.8244116,3.82459,3.8247885,3.8252476,3.8265085,3.827868,3.8280313,3.8282061,3.8283931,3.8284868,3.8285815,3.8287571,3.8291151,3.8292941,3.8296671,3.8300061,3.8301946,3.8305534,3.8307432,3.8308429,3.8309245,3.8311104,3.8312912,3.831472,3.8316487,3.8318304,3.8320114,3.8321923,3.8323711,3.8325518,3.8327356,3.8329191,3.8331047,3.833286,3.8334696,3.8336522,3.8338364,3.833888,3.8340765,3.8342654,3.8344504,3.834639,3.8348214,3.8350013,3.8351686,3.8354637,3.8357429,3.8358684,3.8359334,3.8361712,3.8368228,3.8368768,3.8368933,3.8369657,3.8371422,3.8373694,3.8375409,3.8379076,3.8385005,3.8386282,3.8386524,3.8386822,3.8387766,3.8388893,3.8394147,3.839582,3.8396807,3.8398149,3.8403031,3.8405327,3.840644,3.8408563,3.8410226,3.8415024,3.84153,3.8415581,3.8416765,3.8417437,3.8418552,3.8419672,3.8419984,3.8425142,3.8428774,3.8429806,3.843022,3.843071,3.8431277,3.8431588,3.8433292,3.8440485,3.844189,3.8444425,3.8448247,3.8451788,3.8452998,3.8453579,3.8454705,3.8454976,3.8458518,3.8462154,3.8464285,3.8466976,3.846902,3.8472768,3.8482808,3.8485898,3.8486183,3.8487174,3.8488004,3.8489881,3.8493755,3.84947,3.8497662,3.8500485,3.8502124,3.8503568,3.8504676,3.8504988,3.8508562,3.8509591,3.8514769,3.8517617,3.8521413,3.8522145,3.8524966,3.8526741,3.85274,3.8529016,3.8531076,3.8533776,3.8534331,3.8538061,3.8539011,3.8539461,3.8541086,3.8542542,3.854545,3.8546536,3.854748,3.854783,3.8550303,3.8552273,3.8553513,3.8555185,3.8561631,3.8562709,3.8565985,3.857894,3.8581064,3.8581408,3.8583049,3.8581824,3.8581066,3.8574907,3.8573541,3.8568507,3.8562438,3.8560056,3.8559033,3.8558714,3.8555809,3.8549267,3.8546535,3.8550395,3.854505,3.8553846,3.8549986,3.8553437,3.8560004,3.8554178,3.8553487,3.8563299,3.8564243,3.8564796,3.8565152,3.8565631,3.85693,3.857219,3.857388,3.8575722,3.857901,3.8579783,3.8580778,3.8581731,3.8582411,3.8583762,3.8585877,3.8586307,3.8586908,3.8587496,3.8588082,3.8588554,3.8588872,3.8589109,3.8589352,3.858946,3.8588991,3.8596214,3.8596734,3.8597223,3.8600108,3.8604095,3.8597691,3.8592605,3.858296,3.8582512,3.8580986,3.8582852,3.858308,3.8586948,3.8603394,3.8607032,3.8610721,3.8611026,3.8612022,3.8610334,3.8609996,3.8602494,3.8594749,3.8593568,3.8592061,3.859167,3.8591328,3.8590986,3.8590514,3.8589616,3.8588816,3.8588028,3.8587342,3.858722,3.8587084,3.8587348,3.8587845,3.858838,3.8588729,3.8587177,3.8585483,3.8581381,3.8579082,3.8577506,3.8576112,3.8573464,3.8570111,3.8568609,3.8567995,3.8566168,3.8563157,3.85627,3.8562443,3.8561808,3.8560237,3.8558146,3.8557817,3.8555296,3.8553892,3.8553166,3.8548876,3.8547456,3.8546214,3.8546051,3.8545627,3.8545365,3.8545163,3.8545096,3.8544577,3.8543527,3.8543192,3.8541715,3.8541052,3.8538101,3.8537776,3.8533484,3.8532096,3.8531151,3.85307,3.8526475,3.8523641,3.8522307,3.8517829,3.8510679,3.8510225,3.8509056,3.8506479,3.8503927,3.8501195,3.8499076,3.8497008,3.8496428,3.8496194,3.849521,3.849411,3.8493587,3.8493345,3.8492211,3.8487934,3.8485322,3.84844,3.8480509,3.8478732,3.8475996,3.8475139,3.8474849,3.8473042,3.8471064,3.8470763,3.8469046,3.8467241,3.8464861,3.8462789,3.8461196,3.8460869,3.8460784,3.8458177,3.8457619,3.8457108,3.8455798,3.8455575,3.8455088,3.8454148,3.8453446,3.8453168,3.8452934,3.8445273,3.8443841,3.8440988,3.8440749,3.8439339,3.8437886,3.8437593,3.8437185,3.8435492,3.843454,3.8432964,3.8432288,3.8431289,3.8429443,3.842888,3.8428636,3.8428444,3.8428197,3.842799,3.8427354,3.8426385,3.8425635,3.8424433,3.8422739,3.8421741,3.8421226,3.8420733,3.8420439,3.8420328,3.8420209,3.8420121,3.8420039,3.841858,3.8418091,3.8416891,3.8416317,3.8414401,3.8413243,3.841183,3.8409542,3.8408616,3.8407531,3.8406551,3.8404505,3.8401605,3.8398135,3.8395221,3.8391366,3.8385823,3.8382088,3.8377547,3.8374629,3.837356,3.837258,3.8370691,3.8370344,3.8369939,3.8369456,3.8369375,3.8369397,3.8358163,3.835857,3.8361542,3.8363058,3.8363179,3.8362626,3.83615,3.835905,3.8357602,3.8354784,3.8353729,3.8352768,3.8352183,3.8350187,3.8346857,3.8346273,3.8345413,3.8344668,3.8344427,3.8344366,3.8344193,3.8343658,3.8343238,3.8342096,3.8338467,3.8334381,3.8333486,3.8328715,3.8328403,3.8327838,3.8326399,3.8326554,3.8326531,3.8326344,3.832477,3.8324468,3.832195,3.8319753,3.8318349,3.8313799,3.8312739,3.8312306,3.8310404,3.8309895,3.8308642,3.8305331,3.8304276,3.8302767,3.8302192,3.8301616,3.8300993,3.8300126,3.8296569,3.8296128,3.8292067,3.8291517,3.8291465,3.829132,3.8293377,3.8298011,3.830027,3.8302537,3.8303742,3.8305859,3.8306294,3.8306674,3.8307258,3.830799,3.8308684,3.8311386,3.831262,3.8315412,3.8317737,3.8327901,3.8327829,3.8327791,3.8327145,3.8326936,3.8326992,3.8327063,3.8327192,3.8327254,3.8327465,3.8329023,3.8333684,3.8334086,3.8334783,3.8334905,3.833518,3.8335321,3.833541,3.8337278,3.8337488,3.8327672,3.8325341,3.8307846,3.8307304,3.8305607,3.8293214,3.828553,3.8276632,3.8271059,3.826655,3.826355,3.8256304,3.8251438,3.8246742,3.823981,3.8234441,3.8225994,3.8221986,3.821631,3.8213382,3.8195104,3.81945,3.8194255,3.819447,3.8196691,3.8196593,3.8195432,3.8192167,3.8188122,3.818709,3.8183302,3.8180984,3.8178214,3.8175177,3.8169863,3.8167916,3.8166608,3.8164501,3.816441,3.8167586,3.8168113,3.8168069,3.816848,3.8169016,3.8169592,3.8170905,3.8171627,3.8174627,3.8177212,3.8181994,3.81822,3.8181891,3.8181042,3.8180169,3.818066,3.8180544,3.8181396,3.8184938,3.8189545,3.8190494,3.8192095,3.8192322,3.8192538,3.819278,3.819302,3.8192882,3.8192948,3.8193572,3.819345,3.819329,3.819309,3.8192967,3.8192839,3.819206,3.8191435,3.8190975,3.8190264,3.8188242,3.8181481,3.8180726,3.8180046,3.8179315,3.8179155,3.8179327,3.8179943,3.8182674,3.8182771,3.8183174,3.8183838,3.8185243,3.8184428,3.8182536,3.818175,3.8180841,3.8180375,3.8179928,3.8178724,3.8177825,3.8175582,3.8173284,3.8170675,3.8168578,3.8164258,3.8161794,3.8161528]::double precision[],
   array[43.5919083,43.5918206,43.5917458,43.5915652,43.5914466,43.5914173,43.5912906,43.5914891,43.5915448,43.5918276,43.5919757,43.5922509,43.5923862,43.5925103,43.5925908,43.5926552,43.5927177,43.5927458,43.5928019,43.5930187,43.5930329,43.5930924,43.5931072,43.5931131,43.5930642,43.5928947,43.5927145,43.5926954,43.5926708,43.5926741,43.5926803,43.592699,43.5927373,43.5928537,43.5929099,43.5929969,43.5931212,43.593154,43.593213,43.59324,43.5932556,43.5932729,43.5933147,43.5933566,43.5934,43.5934514,43.5935022,43.593551,43.5935981,43.5936458,43.5936892,43.5937289,43.5937634,43.5937956,43.5938281,43.5938641,43.5938949,43.5939262,43.5939321,43.5939661,43.5940022,43.5940346,43.5940707,43.5941264,43.5941941,43.5942793,43.5944481,43.5946947,43.5948318,43.594913,43.5952969,43.5959242,43.5960593,43.5961029,43.5961971,43.5963343,43.5964684,43.5965468,43.5966724,43.5968195,43.5968411,43.5968456,43.5968512,43.5968772,43.596916,43.5971042,43.5972037,43.59726,43.597306,43.5976631,43.5978001,43.5978565,43.5979854,43.5980918,43.5983912,43.5984084,43.5984259,43.5984998,43.5985501,43.5986299,43.5987087,43.5987304,43.5991316,43.599424,43.5995095,43.5995427,43.5995875,43.5996287,43.599643,43.5997372,43.6001106,43.6001839,43.6003012,43.6005143,43.6006778,43.6007337,43.6007606,43.6008227,43.6008343,43.6009872,43.6011086,43.6011804,43.601253,43.6012814,43.6013154,43.6013573,43.6013299,43.6013274,43.6013056,43.6012783,43.6012165,43.6010892,43.6010581,43.6010006,43.6009885,43.6010047,43.601029,43.6010581,43.6010663,43.6011765,43.6012072,43.6013703,43.6014626,43.6015924,43.6016195,43.6017318,43.6018035,43.6018325,43.6019036,43.6019943,43.6021131,43.6021371,43.6022985,43.6023388,43.6023579,43.6024268,43.6024867,43.6026063,43.6026525,43.6026926,43.6027075,43.6028013,43.6028815,43.6029203,43.6029738,43.6032112,43.6032503,43.6033692,43.6038793,43.603994,43.6040125,43.6041361,43.6041823,43.6042065,43.604403,43.6044431,43.6046033,43.604792,43.6048553,43.6048825,43.6048915,43.6049733,43.6051218,43.6052982,43.6060399,43.6062898,43.607292,43.6075741,43.6081733,43.6090473,43.6090065,43.6102641,43.6104399,43.6104883,43.6105259,43.610548,43.6105777,43.6108189,43.6110388,43.6111147,43.6111693,43.6114589,43.6115147,43.6115881,43.611661,43.6117131,43.6118111,43.6119766,43.6120443,43.6121364,43.6122234,43.6123355,43.6124145,43.612523,43.6126267,43.6127162,43.6127605,43.6133676,43.6145781,43.6146428,43.6147037,43.6148279,43.615009,43.6154371,43.6157338,43.6160608,43.616077,43.6161284,43.6161918,43.6162006,43.6163091,43.6167168,43.6168308,43.6169812,43.6169938,43.617029,43.6171453,43.6171657,43.6176767,43.6182051,43.6182856,43.6183881,43.6184187,43.618448,43.618475,43.6185261,43.6186198,43.6187305,43.6188661,43.6190333,43.6191369,43.6192516,43.6194445,43.6197208,43.6199169,43.6200798,43.6202169,43.6203272,43.6205092,43.6206189,43.6206979,43.6207817,43.6209195,43.6210647,43.6211348,43.6211604,43.6212449,43.6214328,43.6214637,43.621481,43.621521,43.6216115,43.6217542,43.6217747,43.6219336,43.6220178,43.6220614,43.6223451,43.6224477,43.6225846,43.6226133,43.6226885,43.6227532,43.6228033,43.6228198,43.6229268,43.6230985,43.6231531,43.6233266,43.6234043,43.6236248,43.623649,43.6239379,43.6240313,43.6240949,43.6241253,43.6243569,43.6244956,43.6245507,43.6247358,43.6250021,43.625019,43.625068,43.6251759,43.6252828,43.6254465,43.6255875,43.6257506,43.6257973,43.625816,43.6258953,43.6259855,43.62602,43.626036,43.6261107,43.6264214,43.6265936,43.6266543,43.6268527,43.6269431,43.6270658,43.6271062,43.6271199,43.6272054,43.6272896,43.6273024,43.6273752,43.627484,43.6276429,43.6278278,43.6280234,43.6280636,43.628074,43.6284384,43.6284986,43.6285495,43.6286557,43.6286705,43.6287069,43.6287818,43.6288317,43.6288467,43.6288593,43.6292729,43.6293502,43.6295021,43.6295148,43.6295873,43.6296917,43.6297123,43.6297411,43.6298532,43.6299163,43.6300773,43.6301475,43.6302118,43.6304357,43.6305016,43.6305276,43.6305481,43.6305749,43.6305975,43.630657,43.6307071,43.6307306,43.6307575,43.630724,43.6306516,43.6305903,43.630503,43.6304304,43.6304033,43.6303699,43.6303451,43.6303173,43.6299132,43.6297693,43.6294377,43.6293051,43.6289845,43.628834,43.6286576,43.6283947,43.6283001,43.6281964,43.628103,43.6279109,43.6276567,43.6273793,43.6271748,43.626911,43.6265716,43.626358,43.6260975,43.6259231,43.625847,43.6257645,43.6255805,43.6255506,43.6254975,43.6254186,43.6253674,43.6253089,43.624535,43.6240965,43.6235548,43.6231954,43.6230555,43.6228218,43.622669,43.6224781,43.6224486,43.6224647,43.6223888,43.6223088,43.6222605,43.6220955,43.6218378,43.6217926,43.6216984,43.6215103,43.6214317,43.6213979,43.6213724,43.6213144,43.621269,43.6211504,43.6208553,43.620514,43.6204418,43.620001,43.6199758,43.6199405,43.6197123,43.6196457,43.6196308,43.619508,43.6192137,43.6191493,43.6186844,43.6183596,43.6181673,43.6174649,43.6173175,43.6172657,43.6170372,43.6169852,43.6168513,43.6165081,43.6163626,43.6161545,43.616075,43.6159955,43.615919,43.6158129,43.6153495,43.6152949,43.6147811,43.6146549,43.6146424,43.6146078,43.6146232,43.6146968,43.6147229,43.6147444,43.6147528,43.6147725,43.6147755,43.6147781,43.6147847,43.614788,43.6147904,43.6147951,43.6147947,43.6147853,43.6147767,43.6147353,43.6146556,43.6146137,43.6139043,43.6136068,43.6132772,43.6131565,43.6130389,43.6129819,43.6128096,43.6124234,43.6113147,43.6112235,43.6110379,43.6110052,43.6109282,43.6108888,43.6108656,43.6103782,43.6102694,43.6104278,43.6104655,43.6108318,43.6108205,43.610886,43.6111411,43.6113097,43.6114647,43.6115439,43.611579,43.6115548,43.6115245,43.611466,43.6112899,43.6110474,43.6106692,43.609469,43.6089417,43.6083067,43.6079338,43.6070061,43.6069883,43.6066543,43.6065292,43.6063915,43.6061839,43.6058835,43.6053827,43.6050067,43.6048179,43.6036827,43.6034734,43.603247,43.6030399,43.6030118,43.6029965,43.6029646,43.6027755,43.6026273,43.602195,43.6018835,43.6017068,43.6015771,43.6014356,43.6011566,43.6007576,43.6005999,43.600208,43.6000409,43.5997532,43.5996926,43.5995406,43.5994047,43.5991571,43.5990375,43.5989253,43.5988345,43.5985585,43.5983458,43.5982879,43.5981583,43.5981154,43.5980748,43.5980289,43.5979836,43.5978969,43.5978395,43.597792,43.59773,43.5976489,43.5975478,43.5974858,43.5974205,43.5972418,43.5970986,43.596993,43.59683,43.5966934,43.596353,43.5963204,43.5962618,43.596136,43.5960121,43.5959192,43.5957913,43.5955187,43.5953303,43.5951182,43.5948517,43.5946043,43.5944719,43.594194,43.5940674,43.5939515,43.593801,43.5936044,43.5934181,43.5932871,43.5931389,43.5928693,43.5926357,43.5924802,43.592261,43.5919942,43.5919083]::double precision[]),
  ('Prés d''Arènes', 3.8711234, 3.9053604, 43.5758117, 43.6036158,
   array[3.8711234,3.8714898,3.8719866,3.8720958,3.8724125,3.8729519,3.8731713,3.8733988,3.8744519,3.8749024,3.8755101,3.875933,3.8765439,3.8767864,3.8773013,3.8775097,3.8777072,3.8781051,3.8783029,3.8786488,3.8789945,3.8793603,3.879498,3.8797893,3.8800722,3.8802729,3.8807088,3.8822597,3.8825724,3.8827748,3.8837275,3.8841035,3.8845784,3.8848286,3.8854391,3.8856143,3.8857933,3.8862801,3.8864758,3.886621,3.886764,3.8869101,3.8870436,3.8871825,3.8873181,3.8874433,3.8875555,3.8877011,3.887898,3.8882819,3.8886298,3.8888055,3.8898736,3.8900419,3.8903215,3.8905557,3.8907201,3.8908766,3.8913264,3.8916331,3.8919704,3.8925818,3.8926063,3.8926293,3.8926802,3.8927181,3.892779,3.8928238,3.8928878,3.8929665,3.8930155,3.8930764,3.8931422,3.893273,3.8933797,3.8935863,3.8941397,3.8945952,3.8948063,3.8951029,3.8955434,3.8971452,3.897594,3.8982417,3.8996838,3.9005045,3.9006129,3.9007561,3.9012238,3.9020626,3.9029169,3.9034369,3.9040019,3.9042798,3.9051678,3.9053604,3.9048386,3.9044911,3.9043348,3.9040458,3.903645,3.9035678,3.9033204,3.9017272,3.89956,3.8989611,3.8986426,3.8980982,3.8979263,3.897226,3.896563,3.8961916,3.8960036,3.895727,3.8956026,3.89535,3.8952944,3.8950849,3.8946975,3.8941983,3.8940753,3.8939849,3.8939017,3.8938496,3.893623,3.8934568,3.8929829,3.892931,3.8928238,3.8926993,3.8919671,3.8919123,3.8917918,3.8914114,3.8912484,3.8910616,3.8906317,3.890549,3.8905258,3.89051,3.8904657,3.890317,3.8901699,3.8900751,3.8900261,3.889993,3.8895477,3.8891938,3.8889491,3.8887828,3.8886721,3.8884962,3.8883799,3.8882924,3.8882068,3.8879546,3.8875251,3.8871473,3.8870305,3.8867379,3.8866709,3.8866094,3.8865625,3.886483,3.886388,3.886304,3.8862422,3.8861845,3.886124,3.8860011,3.8859638,3.8858088,3.8857137,3.8856496,3.8854848,3.8854044,3.8852224,3.8851335,3.8850687,3.8849591,3.884775,3.884678,3.8845582,3.8828279,3.8826321,3.8824579,3.8824231,3.8816452,3.8815764,3.88091,3.8802607,3.8793384,3.8789376,3.8782818,3.87822,3.8778084,3.8774923,3.8772406,3.8771906,3.8771494,3.8771485,3.8771468,3.8771454,3.8771614,3.876391,3.8756544,3.8747243,3.8736114,3.8711234]::double precision[],
   array[43.5758117,43.5759398,43.5760923,43.5761174,43.5761854,43.576313,43.5763945,43.5764877,43.5769443,43.577186,43.5775871,43.5778743,43.5782834,43.578435,43.5787373,43.5788499,43.5789524,43.579162,43.5792712,43.5794437,43.5796306,43.5798411,43.5799058,43.5800388,43.5801567,43.5802244,43.5803571,43.5807589,43.580844,43.5808992,43.5812426,43.5813812,43.5815541,43.5816456,43.5818756,43.5819529,43.5820341,43.5823172,43.582434,43.5825379,43.5826395,43.582738,43.5828458,43.5829553,43.5830601,43.5831712,43.5831944,43.5832421,43.5833202,43.5834596,43.5836115,43.5836838,43.5840888,43.5841727,43.5842795,43.5843927,43.5844809,43.5845751,43.5848713,43.5850724,43.5852909,43.5856771,43.5857074,43.5857761,43.5858816,43.5859545,43.5860486,43.5861158,43.5861932,43.5862806,43.5863276,43.5863847,43.5864375,43.586522,43.5865705,43.5866529,43.5868792,43.5870879,43.5871819,43.5872901,43.5874474,43.5879032,43.5880718,43.588298,43.5885826,43.5887662,43.5887609,43.5887539,43.5890378,43.5895667,43.5901173,43.5905002,43.5908273,43.590957,43.5913567,43.5914428,43.5917895,43.5921091,43.5923285,43.59292,43.5938113,43.5939405,43.5941789,43.5954183,43.5968635,43.5974953,43.5978814,43.5990459,43.5992778,43.599944,43.6004137,43.6002232,43.6001712,43.6000492,43.5999859,43.5998023,43.5997921,43.5996795,43.5994144,43.5996314,43.5996725,43.5997064,43.5997511,43.5998001,43.6000584,43.6002418,43.6008122,43.600862,43.601008,43.6011337,43.601918,43.6019802,43.6021147,43.6025189,43.6027116,43.6029174,43.6034282,43.6035168,43.6035397,43.6035586,43.6036061,43.6036049,43.6036158,43.6036153,43.6036138,43.6036116,43.6035826,43.6035623,43.6035489,43.603532,43.6035102,43.6034524,43.6034103,43.6033841,43.6033546,43.603249,43.6030637,43.602918,43.6028499,43.6026891,43.6026464,43.6026122,43.6025921,43.6025581,43.6025416,43.60253,43.6025162,43.6025005,43.6024812,43.6024324,43.6024118,43.6023259,43.6022634,43.6022212,43.6021128,43.6020598,43.6019566,43.6019073,43.6018848,43.6018577,43.6018293,43.6018143,43.6017989,43.6015708,43.601545,43.6014819,43.6014696,43.601195,43.6011732,43.6009924,43.6008261,43.6005778,43.6004808,43.600322,43.6003054,43.6001995,43.6001237,43.6000638,43.5982183,43.5968413,43.5967439,43.5965607,43.5963836,43.5904846,43.5857828,43.5834737,43.5815128,43.5795789,43.5758117]::double precision[]),
  ('Centre', 3.854505, 3.8979315, 43.5993497, 43.6273678,
   array[3.854505,3.8550395,3.8546535,3.8549267,3.8555809,3.8558714,3.8559033,3.8560056,3.8562438,3.8568507,3.8573541,3.8574907,3.8581066,3.8581824,3.8583049,3.8584614,3.8584921,3.8586774,3.8593325,3.8603055,3.8608949,3.8614413,3.8614915,3.8615618,3.8622946,3.8625714,3.8630855,3.8631605,3.8636453,3.8638007,3.8638294,3.8646755,3.8651584,3.8657109,3.8657905,3.8666194,3.8667478,3.8668155,3.8668635,3.8676964,3.8680886,3.8687087,3.8692722,3.869691,3.8700267,3.8702992,3.8705645,3.8707503,3.8709447,3.8710522,3.8718203,3.8720672,3.8723055,3.8725001,3.8726807,3.8728897,3.8732751,3.8734001,3.8734813,3.8736224,3.8741252,3.8743249,3.8746545,3.875169,3.8753598,3.8754977,3.8755777,3.8756055,3.8756429,3.8756707,3.875829,3.8758693,3.8762341,3.8763956,3.8765864,3.8766262,3.8767767,3.8772406,3.8774923,3.8778084,3.87822,3.8782818,3.8789376,3.8793384,3.8802607,3.88091,3.8815764,3.8816452,3.8824231,3.8824579,3.8826321,3.8828279,3.8845582,3.884678,3.884775,3.8849591,3.8850687,3.8851335,3.8852224,3.8854044,3.8854848,3.8856496,3.8857137,3.8858088,3.8859638,3.8860011,3.886124,3.8861845,3.8862422,3.886304,3.886388,3.886483,3.8865625,3.8866094,3.8866709,3.8867379,3.8870305,3.8871473,3.8875251,3.8879546,3.8882068,3.8882924,3.8883799,3.8884962,3.8886721,3.8887828,3.8889491,3.8891938,3.8895477,3.889993,3.8900261,3.8900751,3.8901699,3.890317,3.8904657,3.8904172,3.8903912,3.8903735,3.8902773,3.8902645,3.8900079,3.889926,3.8899686,3.8899999,3.8907945,3.8920064,3.8920583,3.8920855,3.8922338,3.8923201,3.8932149,3.8938311,3.8938744,3.8940988,3.8941505,3.8942349,3.894288,3.8943216,3.8946102,3.8951382,3.895316,3.8953487,3.8956586,3.8958156,3.8960132,3.8962316,3.8962906,3.8965409,3.8971977,3.8971984,3.8972306,3.8973164,3.8972293,3.8972227,3.8970743,3.8966727,3.8965249,3.8961549,3.8957368,3.8951707,3.8949621,3.8945815,3.893713,3.8933798,3.8932568,3.8932478,3.8933126,3.8934902,3.8936459,3.8939572,3.8943436,3.8948834,3.8955905,3.8959298,3.8962038,3.8963535,3.896472,3.8966259,3.8966751,3.8968123,3.8968542,3.8968523,3.896814,3.8965657,3.8964152,3.8963984,3.8964249,3.8964844,3.8968593,3.8970321,3.8976803,3.8977822,3.8977273,3.8977881,3.8979315,3.8979278,3.8979,3.8979017,3.8978561,3.8976462,3.8975273,3.8974421,3.8973509,3.8971991,3.8971098,3.8969362,3.896752,3.8963911,3.8960487,3.8960199,3.8959789,3.8959497,3.895936,3.895791,3.8951009,3.8950114,3.8936183,3.8930857,3.8928455,3.8924723,3.8924437,3.8923245,3.8922903,3.8921089,3.8919362,3.8912967,3.8893149,3.8891417,3.888599,3.8881418,3.8880552,3.8879973,3.8879351,3.8874,3.8871402,3.8870207,3.8862772,3.8854352,3.8853698,3.885186,3.884968,3.8844886,3.8841881,3.8838639,3.8834866,3.8831706,3.8828866,3.8826252,3.8823641,3.8819408,3.8818094,3.8806244,3.8802057,3.8794467,3.8794108,3.8792927,3.879167,3.8790355,3.8789296,3.8788992,3.8786424,3.8774779,3.8774285,3.8772731,3.8771399,3.8770917,3.8766082,3.8761106,3.8760722,3.8758765,3.8753653,3.8753261,3.8752115,3.8751339,3.8750127,3.8748901,3.8747132,3.8738935,3.8732074,3.8731888,3.8731647,3.8729862,3.8728392,3.8727886,3.8726499,3.8724964,3.8723739,3.8721508,3.8720736,3.8719847,3.8716116,3.8706832,3.8702586,3.8699638,3.8699141,3.8697447,3.8694834,3.8693224,3.8692619,3.869153,3.8681367,3.8680506,3.8679772,3.8674204,3.8672147,3.8664947,3.8659913,3.8654866,3.865224,3.8649831,3.8647011,3.8646489,3.8645548,3.864459,3.8644423,3.8638023,3.8635615,3.8627476,3.8624365,3.8622889,3.8621417,3.8620662,3.861856,3.8610849,3.860942,3.8603985,3.8601198,3.8599572,3.8597105,3.8595034,3.859166,3.8588388,3.8587329,3.8585747,3.8583656,3.8582104,3.858125,3.8580436,3.8579227,3.8577506,3.8579082,3.8581381,3.8585483,3.8587177,3.8588729,3.858838,3.8587845,3.8587348,3.8587084,3.858722,3.8587342,3.8588028,3.8588816,3.8589616,3.8590514,3.8590986,3.8591328,3.859167,3.8592061,3.8593568,3.8594749,3.8602494,3.8609996,3.8610334,3.8612022,3.8611026,3.8610721,3.8607032,3.8603394,3.8586948,3.858308,3.8582852,3.8580986,3.8582512,3.858296,3.8592605,3.8597691,3.8604095,3.8600108,3.8597223,3.8596734,3.8596214,3.8588991,3.858946,3.8589352,3.8589109,3.8588872,3.8588554,3.8588082,3.8587496,3.8586908,3.8586307,3.8585877,3.8583762,3.8582411,3.8581731,3.8580778,3.8579783,3.857901,3.8575722,3.857388,3.857219,3.85693,3.8565631,3.8565152,3.8564796,3.8564243,3.8563299,3.8553487,3.8554178,3.8560004,3.8553437,3.8549986,3.8553846,3.854505]::double precision[],
   array[43.6062898,43.6060399,43.6052982,43.6051218,43.6049733,43.6048915,43.6048825,43.6048553,43.604792,43.6046033,43.6044431,43.604403,43.6042065,43.6041823,43.6041361,43.6040845,43.6040757,43.6040226,43.6038318,43.6036488,43.6035365,43.6033987,43.6033858,43.6033677,43.603174,43.6031108,43.6029619,43.6029402,43.6028011,43.6027634,43.6027561,43.6025949,43.6024973,43.6023303,43.6023065,43.6020631,43.6020278,43.6020196,43.6020138,43.6016596,43.6015913,43.6014998,43.6013133,43.601137,43.6009671,43.600803,43.6006441,43.6005275,43.6004113,43.6003459,43.5998834,43.5997417,43.5996332,43.5995551,43.5994954,43.5994367,43.5993624,43.5993497,43.5993578,43.5993838,43.5994764,43.5995132,43.5995771,43.599674,43.5997067,43.5997342,43.5997455,43.5997494,43.5997546,43.5997585,43.5997808,43.5997865,43.5998534,43.5998809,43.5999137,43.5999205,43.5999482,43.6000638,43.6001237,43.6001995,43.6003054,43.600322,43.6004808,43.6005778,43.6008261,43.6009924,43.6011732,43.601195,43.6014696,43.6014819,43.601545,43.6015708,43.6017989,43.6018143,43.6018293,43.6018577,43.6018848,43.6019073,43.6019566,43.6020598,43.6021128,43.6022212,43.6022634,43.6023259,43.6024118,43.6024324,43.6024812,43.6025005,43.6025162,43.60253,43.6025416,43.6025581,43.6025921,43.6026122,43.6026464,43.6026891,43.6028499,43.602918,43.6030637,43.603249,43.6033546,43.6033841,43.6034103,43.6034524,43.6035102,43.603532,43.6035489,43.6035623,43.6035826,43.6036116,43.6036138,43.6036153,43.6036158,43.6036049,43.6036061,43.6036567,43.603686,43.6037049,43.6037962,43.6038085,43.6040304,43.6041017,43.6041232,43.6041425,43.6045684,43.605116,43.6051435,43.6051803,43.6054154,43.6054317,43.6056605,43.6058416,43.6058525,43.6059132,43.6059272,43.605949,43.6059616,43.6059695,43.6060334,43.6061803,43.6062305,43.6062389,43.6063123,43.6063463,43.6063712,43.6063963,43.6063972,43.6063851,43.6063553,43.606818,43.6079133,43.6086164,43.6091068,43.6094986,43.6106835,43.6118784,43.6121859,43.6125934,43.6130007,43.6133549,43.6135269,43.6142249,43.6158967,43.616349,43.616626,43.616767,43.6169292,43.6171552,43.6173151,43.617457,43.6175231,43.617533,43.6175329,43.6175608,43.6176312,43.6177087,43.6178121,43.6182207,43.6184024,43.619098,43.6194664,43.6197734,43.6199768,43.6205649,43.6212232,43.6214206,43.6215429,43.6216486,43.6220322,43.6223583,43.6233904,43.6237825,43.6244539,43.6248881,43.6254154,43.6256875,43.6260224,43.6260631,43.6261572,43.6265913,43.6267016,43.6267528,43.6268083,43.6269051,43.6269768,43.6270848,43.627213,43.6273678,43.6270988,43.6270712,43.627032,43.6270042,43.6269911,43.6268525,43.6261925,43.6261068,43.6247822,43.6242678,43.6240423,43.6236906,43.6236636,43.6236569,43.623655,43.6236448,43.6236823,43.6239434,43.6247012,43.6247621,43.6248779,43.6249755,43.624994,43.6250041,43.6250121,43.6251301,43.625197,43.6252386,43.6255658,43.6260705,43.6261223,43.6262404,43.6262708,43.6262693,43.6262587,43.6262325,43.6261943,43.6261619,43.6261282,43.6260873,43.6260443,43.6259683,43.6259463,43.6257776,43.6257273,43.6256423,43.6256383,43.6256259,43.6256274,43.6256384,43.6256662,43.6256742,43.6257417,43.6260513,43.6260645,43.6261009,43.6261352,43.6261487,43.6262841,43.6264231,43.6264333,43.6264879,43.6266237,43.6266341,43.6266605,43.6266784,43.6267064,43.6267287,43.6267591,43.6268949,43.6269827,43.6269851,43.6269882,43.6270075,43.6270258,43.6270297,43.6270404,43.6270419,43.6270411,43.6270354,43.6270317,43.6269978,43.6269792,43.6269298,43.6269002,43.626873,43.6268712,43.626899,43.626926,43.6268998,43.6268579,43.626841,43.6266832,43.6266708,43.6266634,43.6265789,43.6265488,43.6264058,43.6262776,43.6260661,43.6259373,43.6257936,43.6256111,43.6255729,43.6255091,43.625449,43.6254382,43.6250016,43.6248501,43.624346,43.62415,43.6240416,43.6239139,43.623848,43.6236961,43.6231486,43.6230569,43.6226785,43.6224858,43.6223872,43.6222213,43.6220604,43.6217965,43.6215568,43.6214595,43.6213056,43.6210911,43.6209362,43.6208566,43.6207882,43.6207289,43.6206979,43.6206189,43.6205092,43.6203272,43.6202169,43.6200798,43.6199169,43.6197208,43.6194445,43.6192516,43.6191369,43.6190333,43.6188661,43.6187305,43.6186198,43.6185261,43.618475,43.618448,43.6184187,43.6183881,43.6182856,43.6182051,43.6176767,43.6171657,43.6171453,43.617029,43.6169938,43.6169812,43.6168308,43.6167168,43.6163091,43.6162006,43.6161918,43.6161284,43.616077,43.6160608,43.6157338,43.6154371,43.615009,43.6148279,43.6147037,43.6146428,43.6145781,43.6133676,43.6127605,43.6127162,43.6126267,43.612523,43.6124145,43.6123355,43.6122234,43.6121364,43.6120443,43.6119766,43.6118111,43.6117131,43.611661,43.6115881,43.6115147,43.6114589,43.6111693,43.6111147,43.6110388,43.6108189,43.6105777,43.610548,43.6105259,43.6104883,43.6104399,43.6102641,43.6090065,43.6090473,43.6081733,43.6075741,43.607292,43.6062898]::double precision[]),
  ('Croix d''Argent', 3.8361712, 3.8772406, 43.5667087, 43.6041361,
   array[3.8361712,3.8362253,3.8362742,3.8365929,3.8367393,3.8370444,3.8370639,3.8374922,3.8378702,3.838128,3.8385102,3.8385595,3.8393263,3.8394259,3.8394844,3.8395012,3.8400119,3.8402289,3.8402596,3.8402721,3.8406049,3.8406219,3.8408469,3.8411595,3.841693,3.8419398,3.8419734,3.8422292,3.8425219,3.842665,3.842858,3.843202,3.8434219,3.843441,3.8434654,3.8434399,3.8439073,3.8441447,3.8444411,3.844727,3.8451456,3.8463239,3.8472585,3.8480515,3.8481395,3.8482535,3.8484117,3.848581,3.8486139,3.8487189,3.8487303,3.8487678,3.8488145,3.8488622,3.8490347,3.8490433,3.8493162,3.8494179,3.8497968,3.8500788,3.8505565,3.8505683,3.8509576,3.851084,3.85131,3.8516383,3.8517104,3.8521049,3.8521894,3.8525904,3.8527852,3.8530385,3.8530674,3.8532007,3.8533529,3.853333,3.8534607,3.8535714,3.8537184,3.8537237,3.8537716,3.8538608,3.8539767,3.8541009,3.8542466,3.8542996,3.8543284,3.8543525,3.8544652,3.8550592,3.8552914,3.8554557,3.855974,3.856023,3.8564903,3.8567317,3.8571382,3.8574653,3.8575982,3.8576669,3.8577281,3.8578228,3.8579155,3.8579615,3.8579778,3.8580283,3.8580418,3.8580653,3.8580745,3.8581681,3.8582759,3.8584241,3.8584505,3.858485,3.8586415,3.8586921,3.8588447,3.8591283,3.8591554,3.8591343,3.8591992,3.8592659,3.8593257,3.8593621,3.8593855,3.8594422,3.8595027,3.8595519,3.8595952,3.8596881,3.8597278,3.859808,3.8600072,3.8601606,3.8603049,3.8603677,3.8604022,3.8604073,3.8604452,3.8604727,3.8604956,3.8605109,3.8605421,3.8605524,3.8605603,3.8605608,3.8605609,3.8605531,3.860646,3.8606523,3.8606508,3.8606485,3.860662,3.8607021,3.8607226,3.8607663,3.8608628,3.860978,3.8613536,3.8620154,3.8621703,3.8630899,3.8633476,3.8636092,3.8637595,3.8639599,3.8643689,3.8648628,3.8651993,3.8652736,3.8654067,3.8656989,3.8658239,3.8659415,3.8660728,3.8662851,3.8665221,3.8666969,3.866838,3.8670114,3.8670704,3.867146,3.8672011,3.8672366,3.867397,3.8675549,3.8676191,3.8676554,3.8681114,3.8686639,3.869083,3.8695061,3.8700413,3.8705685,3.8709265,3.8711234,3.8736114,3.8747243,3.8756544,3.876391,3.8771614,3.8771454,3.8771468,3.8771485,3.8771494,3.8771906,3.8772406,3.8767767,3.8766262,3.8765864,3.8763956,3.8762341,3.8758693,3.875829,3.8756707,3.8756429,3.8756055,3.8755777,3.8754977,3.8753598,3.875169,3.8746545,3.8743249,3.8741252,3.8736224,3.8734813,3.8734001,3.8732751,3.8728897,3.8726807,3.8725001,3.8723055,3.8720672,3.8718203,3.8710522,3.8709447,3.8707503,3.8705645,3.8702992,3.8700267,3.869691,3.8692722,3.8687087,3.8680886,3.8676964,3.8668635,3.8668155,3.8667478,3.8666194,3.8657905,3.8657109,3.8651584,3.8646755,3.8638294,3.8638007,3.8636453,3.8631605,3.8630855,3.8625714,3.8622946,3.8615618,3.8614915,3.8614413,3.8608949,3.8603055,3.8593325,3.8586774,3.8584921,3.8584614,3.8583049,3.8581408,3.8581064,3.857894,3.8565985,3.8562709,3.8561631,3.8555185,3.8553513,3.8552273,3.8550303,3.854783,3.854748,3.8546536,3.854545,3.8542542,3.8541086,3.8539461,3.8539011,3.8538061,3.8534331,3.8533776,3.8531076,3.8529016,3.85274,3.8526741,3.8524966,3.8522145,3.8521413,3.8517617,3.8514769,3.8509591,3.8508562,3.8504988,3.8504676,3.8503568,3.8502124,3.8500485,3.8497662,3.84947,3.8493755,3.8489881,3.8488004,3.8487174,3.8486183,3.8485898,3.8482808,3.8472768,3.846902,3.8466976,3.8464285,3.8462154,3.8458518,3.8454976,3.8454705,3.8453579,3.8452998,3.8451788,3.8448247,3.8444425,3.844189,3.8440485,3.8433292,3.8431588,3.8431277,3.843071,3.843022,3.8429806,3.8428774,3.8425142,3.8419984,3.8419672,3.8418552,3.8417437,3.8416765,3.8415581,3.84153,3.8415024,3.8410226,3.8408563,3.840644,3.8405327,3.8403031,3.8398149,3.8396807,3.839582,3.8394147,3.8388893,3.8387766,3.8386822,3.8386524,3.8386282,3.8385005,3.8379076,3.8375409,3.8373694,3.8371422,3.8369657,3.8368933,3.8368768,3.8368228,3.8361712]::double precision[],
   array[43.5952969,43.5952146,43.5951639,43.5947126,43.5945559,43.5943105,43.5942948,43.5935599,43.5930988,43.5928931,43.5926514,43.5926194,43.5915182,43.5913499,43.5912391,43.5912072,43.5905711,43.5901981,43.5901333,43.5901178,43.5897029,43.5896817,43.5894514,43.5890393,43.5884791,43.5881801,43.588142,43.5878715,43.5875751,43.5874777,43.5874158,43.5872329,43.5870044,43.5870171,43.5869902,43.5869745,43.5865355,43.5863789,43.5862413,43.586162,43.5858507,43.585336,43.5847855,43.5843008,43.5842227,43.5841199,43.5838986,43.5836676,43.5836227,43.5834762,43.5834607,43.5834112,43.5833477,43.5832832,43.5830452,43.5830169,43.5825504,43.5823733,43.5817382,43.5814626,43.5808187,43.5808028,43.5802832,43.5801243,43.5798472,43.5794479,43.5793609,43.5788848,43.578755,43.5781923,43.5779573,43.5776637,43.5776229,43.5773611,43.5772098,43.5771857,43.5768972,43.5766588,43.5763225,43.57631,43.5761678,43.5758707,43.575729,43.5756164,43.5754062,43.5753271,43.5752804,43.5752482,43.5751507,43.574495,43.5741596,43.5739673,43.5735251,43.5734709,43.5730053,43.5727642,43.5723659,43.5720445,43.5719095,43.5718255,43.5717024,43.5716251,43.5712775,43.57113,43.5710232,43.5709658,43.5709476,43.5709299,43.5709142,43.5708528,43.570784,43.570691,43.570674,43.5706502,43.570553,43.570521,43.5704244,43.5702381,43.5702234,43.5701976,43.5701939,43.5701238,43.5700176,43.5698869,43.5697878,43.5695651,43.5693321,43.5691654,43.5690389,43.5687758,43.5686919,43.5685366,43.5681817,43.56796,43.5677651,43.5676855,43.56763,43.5675987,43.5673003,43.5671312,43.5670585,43.5670117,43.5669156,43.5668875,43.5668175,43.5667795,43.5667664,43.5667087,43.5667526,43.5667751,43.566795,43.5668518,43.5669238,43.5670474,43.5670762,43.5671271,43.5672257,43.567345,43.5676976,43.5683075,43.5684516,43.5693354,43.5695652,43.5698479,43.5699957,43.5703234,43.5708248,43.5711498,43.571511,43.5715844,43.5717233,43.5720162,43.572131,43.5722319,43.5723436,43.5725185,43.572728,43.5728779,43.573077,43.5733022,43.5734177,43.5735631,43.5738458,43.5739102,43.5742278,43.5745866,43.5747549,43.5749015,43.5749932,43.5750701,43.5751605,43.5752549,43.5754111,43.575593,43.5757223,43.5758117,43.5795789,43.5815128,43.5834737,43.5857828,43.5904846,43.5963836,43.5965607,43.5967439,43.5968413,43.5982183,43.6000638,43.5999482,43.5999205,43.5999137,43.5998809,43.5998534,43.5997865,43.5997808,43.5997585,43.5997546,43.5997494,43.5997455,43.5997342,43.5997067,43.599674,43.5995771,43.5995132,43.5994764,43.5993838,43.5993578,43.5993497,43.5993624,43.5994367,43.5994954,43.5995551,43.5996332,43.5997417,43.5998834,43.6003459,43.6004113,43.6005275,43.6006441,43.600803,43.6009671,43.601137,43.6013133,43.6014998,43.6015913,43.6016596,43.6020138,43.6020196,43.6020278,43.6020631,43.6023065,43.6023303,43.6024973,43.6025949,43.6027561,43.6027634,43.6028011,43.6029402,43.6029619,43.6031108,43.603174,43.6033677,43.6033858,43.6033987,43.6035365,43.6036488,43.6038318,43.6040226,43.6040757,43.6040845,43.6041361,43.6040125,43.603994,43.6038793,43.6033692,43.6032503,43.6032112,43.6029738,43.6029203,43.6028815,43.6028013,43.6027075,43.6026926,43.6026525,43.6026063,43.6024867,43.6024268,43.6023579,43.6023388,43.6022985,43.6021371,43.6021131,43.6019943,43.6019036,43.6018325,43.6018035,43.6017318,43.6016195,43.6015924,43.6014626,43.6013703,43.6012072,43.6011765,43.6010663,43.6010581,43.601029,43.6010047,43.6009885,43.6010006,43.6010581,43.6010892,43.6012165,43.6012783,43.6013056,43.6013274,43.6013299,43.6013573,43.6013154,43.6012814,43.601253,43.6011804,43.6011086,43.6009872,43.6008343,43.6008227,43.6007606,43.6007337,43.6006778,43.6005143,43.6003012,43.6001839,43.6001106,43.5997372,43.599643,43.5996287,43.5995875,43.5995427,43.5995095,43.599424,43.5991316,43.5987304,43.5987087,43.5986299,43.5985501,43.5984998,43.5984259,43.5984084,43.5983912,43.5980918,43.5979854,43.5978565,43.5978001,43.5976631,43.597306,43.59726,43.5972037,43.5971042,43.596916,43.5968772,43.5968512,43.5968456,43.5968411,43.5968195,43.5966724,43.5965468,43.5964684,43.5963343,43.5961971,43.5961029,43.5960593,43.5959242,43.5952969]::double precision[]),
  ('Mosson', 3.8070597, 3.8382088, 43.6070061, 43.6444515,
   array[3.8070597,3.8071095,3.8072445,3.8074019,3.8077518,3.8079278,3.8084862,3.808611,3.8087945,3.809148,3.8092961,3.8102868,3.8105182,3.8107497,3.8112299,3.8117077,3.8121159,3.8125038,3.8127175,3.8129662,3.813536,3.8135826,3.8136412,3.8140025,3.8140921,3.8145753,3.8147069,3.8149928,3.8156801,3.81593,3.8160921,3.8162427,3.8162505,3.8162278,3.8161512,3.8158411,3.8157872,3.8157054,3.8157001,3.8156707,3.8156173,3.8148267,3.8147379,3.8146237,3.8141987,3.8139852,3.8136731,3.813111,3.8128182,3.8125813,3.8124866,3.8123172,3.8121597,3.8120086,3.8117425,3.8115194,3.8112218,3.811145,3.8110919,3.8110596,3.8111341,3.8111499,3.8110219,3.8109628,3.8108715,3.8103827,3.810324,3.8101085,3.8098526,3.8091733,3.8088856,3.8087403,3.8084447,3.8083964,3.8083706,3.8083289,3.807779,3.807658,3.8075749,3.8075767,3.807616,3.8076338,3.807506,3.8074907,3.8075113,3.8075645,3.8076952,3.8077863,3.8080452,3.8083184,3.8085815,3.8089879,3.8092116,3.8095452,3.8097186,3.809934,3.8101014,3.8105167,3.8107155,3.8108916,3.8111198,3.8113659,3.8116387,3.8117701,3.8120068,3.8121802,3.8122992,3.8124123,3.812562,3.812818,3.8129234,3.8130803,3.8132364,3.8133846,3.8134488,3.8135321,3.813601,3.8136648,3.8137075,3.8138813,3.8139945,3.8145313,3.8149796,3.8151919,3.8153841,3.8155235,3.8156521,3.8160498,3.8166476,3.8168183,3.8170661,3.8171744,3.8172479,3.8172475,3.8173269,3.8175245,3.8176195,3.8176117,3.8177853,3.8183573,3.8184663,3.819095,3.8194552,3.8197018,3.8197512,3.8197375,3.8195764,3.8194992,3.8194363,3.8194054,3.8195104,3.8213382,3.821631,3.8221986,3.8225994,3.8234441,3.823981,3.8246742,3.8251438,3.8256304,3.826355,3.826655,3.8271059,3.8276632,3.828553,3.8293214,3.8305607,3.8307304,3.8307846,3.8325341,3.8327672,3.8337488,3.8337278,3.833541,3.8335321,3.833518,3.8334905,3.8334783,3.8334086,3.8333684,3.8329023,3.8327465,3.8327254,3.8327192,3.8327063,3.8326992,3.8326936,3.8327145,3.8327791,3.8327829,3.8327901,3.8317737,3.8315412,3.831262,3.8311386,3.8308684,3.830799,3.8307258,3.8306674,3.8306294,3.8305859,3.8303742,3.8302537,3.830027,3.8298011,3.8293377,3.829132,3.8291465,3.8291517,3.8292067,3.8296128,3.8296569,3.8300126,3.8300993,3.8301616,3.8302192,3.8302767,3.8304276,3.8305331,3.8308642,3.8309895,3.8310404,3.8312306,3.8312739,3.8313799,3.8318349,3.8319753,3.832195,3.8324468,3.832477,3.8326344,3.8326531,3.8326554,3.8326399,3.8327838,3.8328403,3.8328715,3.8333486,3.8334381,3.8338467,3.8342096,3.8343238,3.8343658,3.8344193,3.8344366,3.8344427,3.8344668,3.8345413,3.8346273,3.8346857,3.8350187,3.8352183,3.8352768,3.8353729,3.8354784,3.8357602,3.835905,3.83615,3.8362626,3.8363179,3.8363058,3.8361542,3.835857,3.8358163,3.8369397,3.8369375,3.8369456,3.8369939,3.8370344,3.8370691,3.837258,3.837356,3.8374629,3.8377547,3.8382088,3.8380046,3.8379828,3.8379056,3.8378811,3.8378264,3.8377382,3.8375196,3.8374981,3.8374539,3.8373807,3.8359533,3.8359166,3.8355405,3.8350354,3.834924,3.8347472,3.8344773,3.8343336,3.8342835,3.8341787,3.8339651,3.8335628,3.8333366,3.8330859,3.8329126,3.8328594,3.8327995,3.8326058,3.8325072,3.8324064,3.8323235,3.8322845,3.8322525,3.8321768,3.8320341,3.8318715,3.8316097,3.8314805,3.8313697,3.831263,3.8312495,3.8313048,3.8313314,3.8313348,3.8313341,3.8313124,3.8312878,3.8312201,3.8312051,3.8311277,3.8309965,3.830975,3.8308971,3.830856,3.830791,3.8306594,3.8303605,3.8301369,3.8300746,3.8299054,3.8295737,3.8293637,3.8288248,3.8286803,3.8283026,3.8280689,3.8279644,3.8279557,3.8279299,3.8279039,3.8278876,3.8278291,3.8278058,3.8277988,3.8277746,3.8277464,3.8276919,3.8276552,3.8276524,3.8275614,3.8275564,3.8274134,3.8273671,3.8272794,3.8272685,3.8271061,3.8271841,3.8272611,3.8274668,3.8277307,3.8280607,3.8281174,3.8281809,3.8282482,3.8283406,3.8284659,3.8286002,3.8287815,3.8288721,3.8289571,3.8290438,3.8290737,3.8291069,3.8291695,3.8291465,3.8288666,3.8288096,3.8286928,3.8286724,3.828625,3.8285145,3.8284392,3.8280116,3.8273946,3.8273125,3.8270879,3.8268593,3.8265586,3.8257366,3.8256437,3.8244348,3.8238752,3.8241599,3.8242922,3.824226,3.8231912,3.8240936,3.8231828,3.8230793,3.8228229,3.822481,3.821561,3.8202138,3.8204833,3.820727,3.8209593,3.8212376,3.8215422,3.8219671,3.8219795,3.8222306,3.8223717,3.8223931,3.8223432,3.8222438,3.8223439,3.8228574,3.8230249,3.8237619,3.8240328,3.8242846,3.8243131,3.8209349,3.8207917,3.8206416,3.8205986,3.820606,3.8205937,3.8206804,3.8207326,3.820834,3.8209297,3.821071,3.8212785,3.8214364,3.8215015,3.8215682,3.8216223,3.8216453,3.8216603,3.8216641,3.8216593,3.8216259,3.8216164,3.8215496,3.8208966,3.8197784,3.8189241,3.818383,3.816079,3.8156382,3.8132584,3.8119778,3.8114854,3.810952,3.8105504,3.8098312,3.8094358,3.8092973,3.8089915,3.8083407,3.8078017,3.8076854,3.8075708,3.8072535,3.8072074,3.807707,3.8078581,3.8079446,3.8079322,3.8079568,3.8079947,3.8080522,3.8080541,3.8080097,3.8080577,3.808071,3.8080275,3.8081617,3.8084107,3.8084163,3.8083879,3.8082754,3.8079062,3.8072025,3.8071034,3.8070727,3.8070597]::double precision[],
   array[43.6346491,43.6345029,43.6343858,43.634328,43.6342574,43.6342636,43.6343103,43.6343054,43.634224,43.6340984,43.6340645,43.6340529,43.6341102,43.6342342,43.6343402,43.6344026,43.6344428,43.6344043,43.6343872,43.634337,43.6338853,43.6338079,43.6336476,43.6331296,43.6329907,43.6327398,43.6326619,43.6324636,43.6319478,43.6317231,43.6315539,43.6313157,43.6311406,43.6309847,43.6307445,43.6301304,43.6299615,43.6292832,43.6292395,43.6290728,43.6289548,43.6282856,43.6282104,43.6281164,43.6278696,43.6277727,43.6276569,43.6274622,43.6272961,43.6271155,43.6269904,43.6268324,43.6266856,43.626599,43.6263786,43.6261232,43.6258925,43.6258484,43.6257846,43.6255857,43.6254557,43.6253539,43.6251946,43.6251759,43.6250965,43.6249351,43.6249349,43.6248895,43.6248539,43.6246756,43.6245458,43.6244541,43.6242049,43.6241343,43.6240966,43.6240637,43.6238021,43.6237583,43.623649,43.6235128,43.6232945,43.6230125,43.622725,43.6224857,43.6224505,43.6224193,43.6221139,43.6220104,43.6219286,43.6219057,43.6219572,43.622064,43.6220952,43.6221467,43.6221683,43.6221667,43.6221492,43.6220247,43.6219474,43.6218657,43.621709,43.6214769,43.6210732,43.6207832,43.6200348,43.6198361,43.6197754,43.6197736,43.6197797,43.6198327,43.6198411,43.6198213,43.6197347,43.6195857,43.6194952,43.619355,43.6192103,43.6191507,43.619122,43.6190581,43.6190019,43.6185642,43.6181183,43.6179298,43.6177448,43.617564,43.6173566,43.6168749,43.6162655,43.6160686,43.6156645,43.6154249,43.6152136,43.6151391,43.6146043,43.614059,43.6135231,43.6127464,43.6124135,43.6115867,43.6113815,43.6101972,43.6094244,43.6087338,43.6084928,43.6083098,43.6077204,43.6075462,43.6072024,43.6070331,43.6070061,43.6079338,43.6083067,43.6089417,43.609469,43.6106692,43.6110474,43.6112899,43.611466,43.6115245,43.6115548,43.611579,43.6115439,43.6114647,43.6113097,43.6111411,43.610886,43.6108205,43.6108318,43.6104655,43.6104278,43.6102694,43.6103782,43.6108656,43.6108888,43.6109282,43.6110052,43.6110379,43.6112235,43.6113147,43.6124234,43.6128096,43.6129819,43.6130389,43.6131565,43.6132772,43.6136068,43.6139043,43.6146137,43.6146556,43.6147353,43.6147767,43.6147853,43.6147947,43.6147951,43.6147904,43.614788,43.6147847,43.6147781,43.6147755,43.6147725,43.6147528,43.6147444,43.6147229,43.6146968,43.6146232,43.6146078,43.6146424,43.6146549,43.6147811,43.6152949,43.6153495,43.6158129,43.615919,43.6159955,43.616075,43.6161545,43.6163626,43.6165081,43.6168513,43.6169852,43.6170372,43.6172657,43.6173175,43.6174649,43.6181673,43.6183596,43.6186844,43.6191493,43.6192137,43.619508,43.6196308,43.6196457,43.6197123,43.6199405,43.6199758,43.620001,43.6204418,43.620514,43.6208553,43.6211504,43.621269,43.6213144,43.6213724,43.6213979,43.6214317,43.6215103,43.6216984,43.6217926,43.6218378,43.6220955,43.6222605,43.6223088,43.6223888,43.6224647,43.6224486,43.6224781,43.622669,43.6228218,43.6230555,43.6231954,43.6235548,43.6240965,43.624535,43.6253089,43.6253674,43.6254186,43.6254975,43.6255506,43.6255805,43.6257645,43.625847,43.6259231,43.6260975,43.626358,43.6265405,43.6265532,43.6266076,43.626625,43.626664,43.6268316,43.6272876,43.6273235,43.6273546,43.6273864,43.6277981,43.6278087,43.6279394,43.628158,43.6282045,43.6282715,43.6283807,43.6284508,43.628482,43.6285472,43.6286812,43.6289287,43.6290309,43.6291514,43.6292432,43.6292769,43.6293322,43.6295402,43.6296411,43.6297309,43.6297892,43.6298173,43.6298302,43.6298599,43.6298985,43.6299425,43.6299939,43.6300168,43.6300338,43.6300493,43.630257,43.6307699,43.6309164,43.630956,43.6309889,43.6312092,43.6313545,43.6315997,43.6316484,43.631899,43.6322301,43.6322765,43.6324451,43.6325341,43.6326363,43.632843,43.6332627,43.6335223,43.6335875,43.6337779,43.6340622,43.6342159,43.634619,43.6347271,43.6350747,43.6353705,43.6355834,43.6356013,43.6356766,43.635752,43.6358216,43.63607,43.6362001,43.6362384,43.6363735,43.6365017,43.6367492,43.6369155,43.6369283,43.6373711,43.6373959,43.6378628,43.6379907,43.6381158,43.6381509,43.6386837,43.6387082,43.6387298,43.6387962,43.6388901,43.6390161,43.6390359,43.6390591,43.6390836,43.6391065,43.6391129,43.639097,43.6390349,43.6389765,43.6389216,43.6389652,43.6389864,43.6390062,43.6390487,43.6391077,43.6392562,43.6392857,43.6393453,43.6393562,43.6393808,43.6393911,43.6394435,43.6397796,43.6393743,43.6393376,43.6390809,43.6390054,43.6388659,43.6385776,43.6385703,43.6381208,43.6385677,43.6387468,43.6388093,43.6388562,43.6396488,43.6400489,43.6406316,43.6407497,43.6408534,43.6410967,43.6416306,43.641751,43.642421,43.6424019,43.6422847,43.6421256,43.6419777,43.6418234,43.6420384,43.6422427,43.6426869,43.6429177,43.6432699,43.6433177,43.6433422,43.6433355,43.6433075,43.6430398,43.6429636,43.6428547,43.6428977,43.6442552,43.6443422,43.6444515,43.6444232,43.6444169,43.6444081,43.644319,43.6442773,43.6442113,43.6441579,43.6440978,43.6440171,43.6439506,43.6439122,43.643856,43.6437871,43.643746,43.6436898,43.6436445,43.6435912,43.6434931,43.6434722,43.6434012,43.643395,43.6438367,43.6441741,43.6440992,43.6431791,43.6430031,43.6422145,43.6414255,43.6410489,43.640581,43.6403733,43.6402718,43.6403726,43.6404613,43.6405565,43.6402564,43.6400551,43.6400528,43.6399775,43.6396013,43.6393784,43.6389241,43.6388945,43.6388492,43.6387866,43.6387403,43.638671,43.6385113,43.638267,43.6381418,43.6378554,43.6377018,43.6371638,43.6367439,43.6360904,43.6359969,43.6359193,43.635809,43.6355205,43.6348986,43.6347912,43.6346911,43.6346491]::double precision[]),
  ('Port Marianne', 3.889926, 3.9413208, 43.5914428, 43.6289564,
   array[3.889926,3.8900079,3.8902645,3.8902773,3.8903735,3.8903912,3.8904172,3.8904657,3.89051,3.8905258,3.890549,3.8906317,3.8910616,3.8912484,3.8914114,3.8917918,3.8919123,3.8919671,3.8926993,3.8928238,3.892931,3.8929829,3.8934568,3.893623,3.8938496,3.8939017,3.8939849,3.8940753,3.8941983,3.8946975,3.8950849,3.8952944,3.89535,3.8956026,3.895727,3.8960036,3.8961916,3.896563,3.897226,3.8979263,3.8980982,3.8986426,3.8989611,3.89956,3.9017272,3.9033204,3.9035678,3.903645,3.9040458,3.9043348,3.9044911,3.9048386,3.9053604,3.905472,3.9057467,3.9058943,3.9062087,3.9071789,3.9082974,3.9089591,3.9118976,3.9131934,3.9140058,3.9146204,3.9150424,3.915438,3.9163823,3.9172432,3.9184032,3.9186574,3.9194894,3.9197781,3.9200103,3.9205315,3.9213848,3.9223663,3.922573,3.9236587,3.924067,3.9244163,3.9248121,3.9256302,3.9260406,3.9262448,3.9267844,3.9271052,3.9286706,3.9290517,3.9298119,3.9300295,3.9309936,3.9315065,3.9321668,3.9339789,3.9341425,3.9347048,3.9347972,3.9349397,3.9358143,3.9363547,3.936911,3.9374168,3.9376185,3.93777,3.9378065,3.9379979,3.9381532,3.938343,3.9384669,3.9385152,3.9385789,3.9386389,3.9387018,3.9387705,3.9388399,3.9388942,3.9390095,3.9391235,3.93917,3.9392521,3.9392856,3.9393219,3.9393931,3.9394905,3.9395782,3.9398557,3.9400253,3.9405541,3.9413208,3.9407119,3.9405223,3.9396726,3.9390613,3.9386363,3.9369783,3.9364708,3.9354396,3.9362621,3.9366467,3.936782,3.9376757,3.9377153,3.937715,3.9379119,3.9380548,3.9393291,3.9393191,3.9392233,3.939133,3.9390602,3.9389862,3.9388463,3.9387887,3.9388452,3.9388411,3.9390507,3.9393522,3.9393298,3.9391273,3.9391109,3.939606,3.9380708,3.9375982,3.9374992,3.9374387,3.9373756,3.9373058,3.9372155,3.9372955,3.9370818,3.9366273,3.9365513,3.936021,3.9361874,3.9366212,3.9367031,3.9367355,3.9366621,3.9361685,3.9360516,3.9356946,3.9356035,3.9353903,3.9351377,3.9349352,3.9343783,3.9343525,3.9336922,3.9334467,3.933055,3.9329837,3.9294632,3.9289594,3.9278349,3.9271527,3.9265632,3.9263878,3.9260795,3.9258863,3.925444,3.9253676,3.9252362,3.9250418,3.9245622,3.9227501,3.9224861,3.9211076,3.9209169,3.9208021,3.9206098,3.9203236,3.9189388,3.9186949,3.9184957,3.9165673,3.9158377,3.915414,3.9151833,3.9144908,3.9142837,3.9140947,3.9130834,3.912794,3.912024,3.9112513,3.9110513,3.9101577,3.9097551,3.908586,3.9083886,3.9069123,3.9065958,3.904266,3.9025497,3.8995841,3.8986996,3.8976576,3.8975766,3.8973832,3.8970321,3.8968593,3.8964844,3.8964249,3.8963984,3.8964152,3.8965657,3.896814,3.8968523,3.8968542,3.8968123,3.8966751,3.8966259,3.896472,3.8963535,3.8962038,3.8959298,3.8955905,3.8948834,3.8943436,3.8939572,3.8936459,3.8934902,3.8933126,3.8932478,3.8932568,3.8933798,3.893713,3.8945815,3.8949621,3.8951707,3.8957368,3.8961549,3.8965249,3.8966727,3.8970743,3.8972227,3.8972293,3.8973164,3.8972306,3.8971984,3.8971977,3.8965409,3.8962906,3.8962316,3.8960132,3.8958156,3.8956586,3.8953487,3.895316,3.8951382,3.8946102,3.8943216,3.894288,3.8942349,3.8941505,3.8940988,3.8938744,3.8938311,3.8932149,3.8923201,3.8922338,3.8920855,3.8920583,3.8920064,3.8907945,3.8899999,3.8899686,3.889926]::double precision[],
   array[43.6041017,43.6040304,43.6038085,43.6037962,43.6037049,43.603686,43.6036567,43.6036061,43.6035586,43.6035397,43.6035168,43.6034282,43.6029174,43.6027116,43.6025189,43.6021147,43.6019802,43.601918,43.6011337,43.601008,43.600862,43.6008122,43.6002418,43.6000584,43.5998001,43.5997511,43.5997064,43.5996725,43.5996314,43.5994144,43.5996795,43.5997921,43.5998023,43.5999859,43.6000492,43.6001712,43.6002232,43.6004137,43.599944,43.5992778,43.5990459,43.5978814,43.5974953,43.5968635,43.5954183,43.5941789,43.5939405,43.5938113,43.59292,43.5923285,43.5921091,43.5917895,43.5914428,43.5914929,43.5916159,43.5916201,43.5916407,43.5916756,43.5915041,43.5914945,43.5914653,43.5915078,43.5915346,43.5915606,43.5915876,43.5916447,43.5916543,43.591985,43.5922503,43.5922715,43.5925529,43.5926495,43.5927158,43.5928354,43.5930309,43.5931904,43.5931738,43.5934372,43.5934981,43.5935361,43.5935515,43.5935749,43.593582,43.5935938,43.5936346,43.5936635,43.5937661,43.5938032,43.5938788,43.5938748,43.5940342,43.5941104,43.5942147,43.594462,43.5944795,43.5945585,43.5945572,43.5945987,43.5947406,43.5948504,43.5949396,43.5950033,43.595049,43.5950926,43.5951031,43.5951793,43.5952601,43.5953927,43.5954936,43.595529,43.5955647,43.5956015,43.5956303,43.5956606,43.5956878,43.5956997,43.5957246,43.5957415,43.5957484,43.5957573,43.595761,43.5957678,43.5958027,43.5959177,43.5960215,43.5963471,43.5965141,43.5970267,43.5977313,43.5985731,43.5988245,43.6002789,43.6012122,43.6017617,43.604008,43.6047276,43.6062741,43.6077238,43.6084062,43.6086451,43.6102221,43.6102358,43.6102935,43.6107592,43.6110803,43.6136458,43.613757,43.6148156,43.6152834,43.615925,43.6161582,43.6162147,43.6162168,43.6162388,43.6162806,43.6169529,43.6180854,43.6181932,43.6181708,43.6181928,43.6194344,43.6202284,43.6207467,43.6208554,43.6209868,43.621887,43.62189,43.6224844,43.6225524,43.6229211,43.6228666,43.6242359,43.6250549,43.625039,43.6250267,43.6250354,43.6250968,43.6252479,43.6260393,43.6262915,43.6274019,43.6275568,43.6275659,43.6275631,43.6275419,43.6274435,43.6274389,43.6284867,43.6288185,43.6289564,43.6288847,43.6263504,43.6261663,43.6256863,43.6249683,43.6241415,43.6238218,43.6229876,43.6227046,43.6218696,43.6217433,43.6216072,43.6214401,43.6211284,43.6201068,43.6199911,43.6187586,43.6186342,43.6185216,43.6184106,43.6185022,43.6189312,43.6190146,43.6190446,43.6191056,43.6191639,43.6192377,43.6192998,43.6195782,43.6196577,43.619702,43.620045,43.6201763,43.6206221,43.6209601,43.621014,43.6217418,43.622111,43.6219177,43.6218933,43.6218915,43.621854,43.6216521,43.6216943,43.6219476,43.6220641,43.6222245,43.6222557,43.6222797,43.6223583,43.6220322,43.6216486,43.6215429,43.6214206,43.6212232,43.6205649,43.6199768,43.6197734,43.6194664,43.619098,43.6184024,43.6182207,43.6178121,43.6177087,43.6176312,43.6175608,43.6175329,43.617533,43.6175231,43.617457,43.6173151,43.6171552,43.6169292,43.616767,43.616626,43.616349,43.6158967,43.6142249,43.6135269,43.6133549,43.6130007,43.6125934,43.6121859,43.6118784,43.6106835,43.6094986,43.6091068,43.6086164,43.6079133,43.606818,43.6063553,43.6063851,43.6063972,43.6063963,43.6063712,43.6063463,43.6063123,43.6062389,43.6062305,43.6061803,43.6060334,43.6059695,43.6059616,43.605949,43.6059272,43.6059132,43.6058525,43.6058416,43.6056605,43.6054317,43.6054154,43.6051803,43.6051435,43.605116,43.6045684,43.6041425,43.6041232,43.6041017]::double precision[])
on conflict (nom) do update set lon_min = excluded.lon_min, lon_max = excluded.lon_max, lat_min = excluded.lat_min, lat_max = excluded.lat_max,
  xs = excluded.xs, ys = excluded.ys;

-- Quartier contenant un point (méthode du rayon) ; null hors des quartiers
create or replace function public.quartier_de(lat double precision, lon double precision) returns text
language plpgsql stable set search_path = public as $$
declare q record; i int; j int; n int; dedans boolean;
begin
  if lat is null or lon is null then return null; end if;
  for q in select nom, xs, ys from public.quartiers where lon between lon_min and lon_max and lat between lat_min and lat_max loop
    n := array_length(q.xs, 1); dedans := false; j := n;
    for i in 1..n loop
      if ((q.ys[i] > lat) <> (q.ys[j] > lat))
         and (lon < (q.xs[j] - q.xs[i]) * (lat - q.ys[i]) / (q.ys[j] - q.ys[i]) + q.xs[i]) then
        dedans := not dedans;
      end if;
      j := i;
    end loop;
    if dedans then return q.nom; end if;
  end loop;
  return null;
end $$;

alter table public.sites add column if not exists quartier text;
create index if not exists sites_quartier_idx on public.sites (quartier);

create or replace function public.sites_quartier() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' or new.latitude is distinct from old.latitude or new.longitude is distinct from old.longitude
     or new.quartier is distinct from old.quartier then
    new.quartier := public.quartier_de(new.latitude, new.longitude);
  end if;
  return new;
end $$;
drop trigger if exists sites_quartier on public.sites;
create trigger sites_quartier before insert or update on public.sites
  for each row execute function public.sites_quartier();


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
  techniques text[] := array['id','created_at','updated_at','maj_par','maj_par_nom','verifie_par','verifie_par_nom','gps_releve_le','revoque_le','revoque_par_nom','quartier'];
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
