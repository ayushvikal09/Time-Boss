-- TickTick v2 — Supabase schema
-- Run this in the Supabase SQL editor (one paste).

create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  name text,
  theme_mode text not null default 'auto',
  device_id text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.lists (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  name text not null,
  color int not null default 0,
  status text not null default 'todo',
  position int not null default 0,
  is_archived bool not null default false,
  updated_at timestamptz not null default now()
);

create table if not exists public.tasks (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  list_id uuid references public.lists (id) on delete cascade,
  title text not null,
  notes text,
  due timestamptz,
  start timestamptz,
  remind jsonb,
  priority int not null default 0,
  subtasks jsonb not null default '[]'::jsonb,
  tags jsonb not null default '[]'::jsonb,
  repeat_rule text,
  completed bool not null default false,
  completed_at timestamptz,
  position int not null default 0,
  updated_at timestamptz not null default now()
);

create table if not exists public.goals (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  title text not null,
  type text not null default 'accumulation' check (type in ('deadline','checkin','accumulation')),
  target numeric not null default 1,
  progress numeric not null default 0,
  unit text,
  due date,
  milestones jsonb not null default '[]'::jsonb,
  updated_at timestamptz not null default now()
);

create table if not exists public.pomodoro_sessions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  task_id uuid references public.tasks (id) on delete set null,
  started_at timestamptz not null default now(),
  duration int not null default 1500,
  completed bool not null default false,
  created_at timestamptz not null default now()
);

-- Auto-create a profile row when a user signs up
create or replace function public.handle_new_user()
returns trigger language plpgsql as $$
begin
  insert into public.profiles (id, name)
  values (new.id, coalesce(new.raw_user_meta_data ->> 'name', ''));
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

-- Row Level Security: users only see their own rows
alter table public.profiles  enable row level security;
alter table public.lists      enable row level security;
alter table public.tasks      enable row level security;
alter table public.goals      enable row level security;
alter table public.pomodoro_sessions enable row level security;

create policy "profiles own"  on public.profiles  for all using (auth.uid() = id) with check (auth.uid() = id);
create policy "lists own"     on public.lists      for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "tasks own"     on public.tasks      for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "goals own"     on public.goals      for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "pom own"       on public.pomodoro_sessions for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- Realtime: allow these tables to be replicated for the user's own rows
alter publication supabase_realtime add table public.lists;
alter publication supabase_realtime add table public.tasks;
alter publication supabase_realtime add table public.goals;
alter publication supabase_realtime add table public.pomodoro_sessions;
