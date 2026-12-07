-- Imbuhan P5 app: run this ONCE in Supabase > SQL Editor. Safe to run again (uses IF NOT EXISTS).
-- All tables start with imb5_ so they never clash with your other apps in the same project.

create table if not exists public.imb5_user_state (
  user_id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  stars int not null default 0,
  badges jsonb not null default '[]',
  daily_goal int not null default 2,
  parent_pin_hash text,
  last_exercise int not null default 1,
  updated_at timestamptz not null default now()
);

create table if not exists public.imb5_progress (
  user_id uuid not null references auth.users(id) on delete cascade,
  exercise_id int not null,
  responses jsonb not null default '{}',
  meta jsonb not null default '{}',
  updated_at timestamptz not null default now(),
  primary key (user_id, exercise_id)
);

create table if not exists public.imb5_attempts (
  id uuid primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  exercise_id int not null,           -- 0 = mixed (mock / mistakes)
  mode text not null check (mode in ('normal','mock','mistakes')),
  score int not null,
  total int not null,
  pct int not null,
  al int not null check (al between 1 and 8),
  duration_sec int not null default 0,
  answers jsonb,
  created_at timestamptz not null default now()
);

create table if not exists public.imb5_question_log (
  id uuid primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  attempt_id uuid,
  exercise_id int not null,
  blank_no int not null,
  affix text,
  root_word text,
  selected text,
  correct_text text,
  is_correct boolean not null,
  kind text,                           -- first / retry / mock / mistakes
  time_ms int,
  created_at timestamptz not null default now()
);

create index if not exists imb5_attempts_user_time on public.imb5_attempts (user_id, created_at desc);
create index if not exists imb5_qlog_user_time on public.imb5_question_log (user_id, created_at desc);

-- Security: each learner can only see and change their OWN rows.
alter table public.imb5_user_state  enable row level security;
alter table public.imb5_progress    enable row level security;
alter table public.imb5_attempts    enable row level security;
alter table public.imb5_question_log enable row level security;

do $$
declare t text;
begin
  foreach t in array array['imb5_user_state','imb5_progress','imb5_attempts','imb5_question_log'] loop
    execute format('drop policy if exists "own rows" on public.%I', t);
    execute format('create policy "own rows" on public.%I for all to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()))', t);
    execute format('revoke all on public.%I from anon', t);
  end loop;
end $$;
