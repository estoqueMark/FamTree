-- Run once in Supabase > SQL Editor (role: postgres) BEFORE using the new index.html.
-- Safe to run again.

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
