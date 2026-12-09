-- MathLab offline-first student progress sync.
-- Enable Anonymous Sign-Ins in Supabase Auth before using the Flutter client.

create table public.student_progress (
  user_id uuid not null references auth.users(id) on delete cascade,
  learner_id text not null check (learner_id ~ '^[a-zA-Z0-9_-]{1,20}$'),
  stars integer not null default 0 check (stars >= 0),
  streak integer not null default 0 check (streak >= 0),
  total_attempts integer not null default 0 check (total_attempts >= 0),
  correct_answers integer not null default 0 check (correct_answers >= 0),
  highest_unlocked integer not null default 1 check (highest_unlocked between 1 and 4),
  adventure_highest_unlocked integer not null default 1 check (adventure_highest_unlocked between 1 and 40),
  completed_sessions jsonb not null default '[]'::jsonb,
  session_progress jsonb not null default '{}'::jsonb,
  adventure_stars jsonb not null default '{}'::jsonb,
  status jsonb not null default '{}'::jsonb,
  device_updated_at timestamptz not null,
  updated_at timestamptz not null default now(),
  primary key (user_id, learner_id),
  check (correct_answers <= total_attempts)
);

create table public.student_achievements (
  user_id uuid not null references auth.users(id) on delete cascade,
  learner_id text not null,
  achievement_key text not null,
  unlocked boolean not null default false,
  device_updated_at timestamptz not null,
  updated_at timestamptz not null default now(),
  primary key (user_id, learner_id, achievement_key),
  foreign key (user_id, learner_id)
    references public.student_progress(user_id, learner_id) on delete cascade
);

create table public.student_sessions (
  user_id uuid not null references auth.users(id) on delete cascade,
  learner_id text not null,
  session_key text not null,
  record jsonb not null default '{}'::jsonb,
  device_updated_at timestamptz not null,
  updated_at timestamptz not null default now(),
  primary key (user_id, learner_id, session_key),
  foreign key (user_id, learner_id)
    references public.student_progress(user_id, learner_id) on delete cascade
);

create table public.student_mistakes (
  user_id uuid not null references auth.users(id) on delete cascade,
  learner_id text not null,
  mistake_key text not null,
  session_key text not null,
  mode text not null,
  level integer not null check (level between 1 and 4),
  factor_a integer not null,
  factor_b integer not null,
  correct_answer integer not null,
  given_answer integer,
  hinted boolean not null default false,
  seconds double precision not null default 0 check (seconds >= 0),
  occurred_at timestamptz not null,
  updated_at timestamptz not null default now(),
  primary key (user_id, learner_id, mistake_key),
  foreign key (user_id, learner_id)
    references public.student_progress(user_id, learner_id) on delete cascade
);

create index student_sessions_lookup
  on public.student_sessions (user_id, learner_id, session_key);
create index student_mistakes_by_session
  on public.student_mistakes (user_id, learner_id, session_key, occurred_at desc);

create or replace function public.set_mathlab_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger student_progress_updated_at
before update on public.student_progress
for each row execute function public.set_mathlab_updated_at();
create trigger student_achievements_updated_at
before update on public.student_achievements
for each row execute function public.set_mathlab_updated_at();
create trigger student_sessions_updated_at
before update on public.student_sessions
for each row execute function public.set_mathlab_updated_at();
create trigger student_mistakes_updated_at
before update on public.student_mistakes
for each row execute function public.set_mathlab_updated_at();

alter table public.student_progress enable row level security;
alter table public.student_achievements enable row level security;
alter table public.student_sessions enable row level security;
alter table public.student_mistakes enable row level security;

create policy "Learners manage their progress"
on public.student_progress for all to authenticated
using ((select auth.uid()) = user_id)
with check ((select auth.uid()) = user_id);
create policy "Learners manage their achievements"
on public.student_achievements for all to authenticated
using ((select auth.uid()) = user_id)
with check ((select auth.uid()) = user_id);
create policy "Learners manage their sessions"
on public.student_sessions for all to authenticated
using ((select auth.uid()) = user_id)
with check ((select auth.uid()) = user_id);
create policy "Learners manage their mistakes"
on public.student_mistakes for all to authenticated
using ((select auth.uid()) = user_id)
with check ((select auth.uid()) = user_id);

grant select, insert, update, delete on public.student_progress to authenticated;
grant select, insert, update, delete on public.student_achievements to authenticated;
grant select, insert, update, delete on public.student_sessions to authenticated;
grant select, insert, update, delete on public.student_mistakes to authenticated;

