-- INVENTAIRE DES SITES – migration 1.13.0 (18/12/2026) : problèmes et suggestions (bouton ampoule)
-- À exécuter une fois dans Supabase > SQL Editor, après migration_1_12_0_nom_court_tous.sql. Peut être relancée sans risque.
-- Tout utilisateur actif envoie un problème ou une suggestion ; seul l'administrateur les consulte, les classe et les traite.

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
