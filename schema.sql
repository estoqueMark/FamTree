-- Supabase: SQL Editor > New query > paste this > Run.
create table public.people (
  id text primary key,
  name text not null check (char_length(name) between 1 and 120),
  born text not null default '',
  died text not null default '',
  living boolean not null default true,
  parents text[] not null default '{}',
  partners text[] not null default '{}'
);
create index people_name_idx on public.people (name);

create table public.members (
  user_id uuid primary key references auth.users(id) on delete cascade,
  role text not null default 'viewer' check (role in ('viewer','editor'))
);

alter table public.people enable row level security;
alter table public.members enable row level security;

create function public.is_member() returns boolean language sql stable security definer set search_path = public
as $$ select exists (select 1 from public.members where user_id = auth.uid()) $$;

create function public.is_editor() returns boolean language sql stable security definer set search_path = public
as $$ select exists (select 1 from public.members where user_id = auth.uid() and role = 'editor') $$;

create policy "members read people" on public.people for select to authenticated using (public.is_member());
create policy "editors change people" on public.people for all to authenticated using (public.is_editor()) with check (public.is_editor());
create policy "read own membership" on public.members for select to authenticated using (user_id = auth.uid());

-- Every account you create starts as a viewer.
create function public.add_viewer() returns trigger language plpgsql security definer set search_path = public
as $$ begin insert into public.members (user_id) values (new.id); return new; end $$;
create trigger on_auth_user_created after insert on auth.users for each row execute function public.add_viewer();

-- After creating YOUR account in Authentication > Users, make yourself an editor:
-- update public.members set role = 'editor' where user_id = (select id from auth.users where email = 'you@example.com');
