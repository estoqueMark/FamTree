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

-- Let signed-in users reach the tables (row level security still decides who sees what).
grant usage on schema public to anon, authenticated;
grant select on public.members to authenticated;
grant select, insert, update, delete on public.people to authenticated;

-- Every account you create starts as a viewer.
create function public.add_viewer() returns trigger language plpgsql security definer set search_path = public
as $$ begin insert into public.members (user_id) values (new.id); return new; end $$;
create trigger on_auth_user_created after insert on auth.users for each row execute function public.add_viewer();

-- After creating YOUR account in Authentication > Users, make yourself an editor:
-- update public.members set role = 'editor' where user_id = (select id from auth.users where email = 'you@example.com');

-- ===== Extra details and change history (same as upgrade.sql) =====
-- 1. Richer details for each person
alter table public.people
  add column if not exists aka text not null default '',
  add column if not exists birthplace text not null default '',
  add column if not exists notes text not null default '',
  add column if not exists born_about boolean not null default false,
  add column if not exists died_about boolean not null default false;

do $$ begin
  alter table public.people add constraint people_notes_len check (char_length(notes) <= 2000);
exception when duplicate_object then null; end $$;

-- 2. Change history, so mistakes can be undone
create table if not exists public.history (
  id bigint generated always as identity primary key,
  at timestamptz not null default now(),
  txid bigint not null default txid_current(),
  by_id uuid default auth.uid(),
  by_email text default (auth.jwt() ->> 'email'),
  action text not null check (action in ('insert','update','delete')),
  person_id text not null,
  old jsonb,
  new jsonb
);
create index if not exists history_id_idx on public.history (id desc);
alter table public.history enable row level security;
drop policy if exists "editors read history" on public.history;
create policy "editors read history" on public.history for select to authenticated using (public.is_editor());
grant select on public.history to authenticated;

create or replace function public.log_people() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    insert into public.history (action, person_id, new) values ('insert', new.id, to_jsonb(new));
  elsif tg_op = 'UPDATE' then
    if to_jsonb(new) is distinct from to_jsonb(old) then
      insert into public.history (action, person_id, old, new) values ('update', new.id, to_jsonb(old), to_jsonb(new));
    end if;
  else
    insert into public.history (action, person_id, old) values ('delete', old.id, to_jsonb(old));
  end if;
  return null;
end $$;

drop trigger if exists people_history on public.people;
create trigger people_history after insert or update or delete on public.people
  for each row execute function public.log_people();
