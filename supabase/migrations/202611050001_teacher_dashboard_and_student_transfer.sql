-- Central teacher dashboard and portable learner-data support.
--
-- Apply this *after* 202611020001_offline_progress_sync.sql.  It preserves
-- existing anonymous-device progress rows and adds a secure way to:
--   1. attach student information to a learner record;
--   2. grant a teacher dashboard read-only access to selected learners; and
--   3. move a learner's complete cloud record to a replacement device.
--
-- Do not put a service-role key in a student app. Teacher accounts should use
-- normal Supabase Auth accounts; student devices may continue using anonymous
-- authentication.

create extension if not exists pgcrypto with schema extensions;

create table public.teacher_profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null check (char_length(trim(display_name)) between 1 and 100),
  -- Approved only by a school administrator/service-role workflow.
  is_approved boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- A profile belongs to one synced learner on one current app identity. Keep
-- personally identifying information to the minimum required by the school.
create table public.student_profiles (
  user_id uuid not null references auth.users(id) on delete cascade,
  learner_id text not null check (learner_id ~ '^[a-zA-Z0-9_-]{1,20}$'),
  display_name text not null check (char_length(trim(display_name)) between 1 and 100),
  student_info jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (user_id, learner_id),
  foreign key (user_id, learner_id)
    references public.student_progress(user_id, learner_id) on delete cascade,
  check (jsonb_typeof(student_info) = 'object')
);

-- A teacher explicitly enrolls a learner record.  This join table is the only
-- thing that grants dashboard access; teacher profiles alone grant nothing.
create table public.teacher_students (
  teacher_user_id uuid not null references public.teacher_profiles(user_id) on delete cascade,
  student_user_id uuid not null,
  learner_id text not null,
  added_at timestamptz not null default now(),
  primary key (teacher_user_id, student_user_id, learner_id),
  foreign key (student_user_id, learner_id)
    references public.student_progress(user_id, learner_id) on delete cascade
);
create index teacher_students_student_lookup
  on public.teacher_students (student_user_id, learner_id);

-- A one-use, time-limited package refers to the canonical cloud records rather
-- than duplicating children’s data. Store only a SHA-256 hash of the transfer
-- secret. The raw secret is shown once to the sender and is never recoverable.
create table public.student_transfer_packages (
  id uuid primary key default gen_random_uuid(),
  source_user_id uuid not null,
  learner_id text not null,
  secret_hash text not null,
  expires_at timestamptz not null,
  created_at timestamptz not null default now(),
  redeemed_at timestamptz,
  redeemed_by uuid references auth.users(id) on delete set null,
  foreign key (source_user_id, learner_id)
    references public.student_progress(user_id, learner_id) on delete cascade,
  check (expires_at > created_at),
  check (char_length(secret_hash) = 64)
);
create index student_transfer_packages_source_lookup
  on public.student_transfer_packages (source_user_id, learner_id, expires_at desc);

create trigger teacher_profiles_updated_at
before update on public.teacher_profiles
for each row execute function public.set_mathlab_updated_at();
create trigger student_profiles_updated_at
before update on public.student_profiles
for each row execute function public.set_mathlab_updated_at();

create or replace function public.is_approved_teacher(p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.teacher_profiles
    where user_id = p_user_id and is_approved
  );
$$;

-- Teacher users may edit their names but cannot self-approve with the app key.
create or replace function public.protect_teacher_approval()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if (
       (tg_op = 'INSERT' and new.is_approved)
       or (tg_op = 'UPDATE' and new.is_approved <> old.is_approved)
     ) and coalesce(auth.role(), '') <> 'service_role'
       and current_user <> 'postgres' then
    raise exception 'Teacher approval can only be changed by an administrator';
  end if;
  return new;
end;
$$;
create trigger teacher_profiles_protect_approval
before insert or update on public.teacher_profiles
for each row execute function public.protect_teacher_approval();

alter table public.teacher_profiles enable row level security;
alter table public.student_profiles enable row level security;
alter table public.teacher_students enable row level security;
alter table public.student_transfer_packages enable row level security;

create policy "Teachers manage their own profile"
on public.teacher_profiles for all to authenticated
using ((select auth.uid()) = user_id)
with check ((select auth.uid()) = user_id);

create policy "Learners manage their own profile"
on public.student_profiles for all to authenticated
using ((select auth.uid()) = user_id)
with check ((select auth.uid()) = user_id);
create policy "Teachers read rostered student profiles"
on public.student_profiles for select to authenticated
using (exists (
  select 1 from public.teacher_students ts
  where ts.teacher_user_id = (select auth.uid())
    and public.is_approved_teacher((select auth.uid()))
    and ts.student_user_id = student_profiles.user_id
    and ts.learner_id = student_profiles.learner_id
));

create policy "Teachers manage their roster"
on public.teacher_students for all to authenticated
using (teacher_user_id = (select auth.uid()) and public.is_approved_teacher((select auth.uid())))
with check (teacher_user_id = (select auth.uid()) and public.is_approved_teacher((select auth.uid())));

-- Teacher dashboard policies: teachers may read, never alter, enrolled data.
create policy "Teachers read rostered progress"
on public.student_progress for select to authenticated
using (exists (
  select 1 from public.teacher_students ts
  where ts.teacher_user_id = (select auth.uid())
    and public.is_approved_teacher((select auth.uid()))
    and ts.student_user_id = student_progress.user_id
    and ts.learner_id = student_progress.learner_id
));
create policy "Teachers read rostered achievements"
on public.student_achievements for select to authenticated
using (exists (
  select 1 from public.teacher_students ts
  where ts.teacher_user_id = (select auth.uid())
    and public.is_approved_teacher((select auth.uid()))
    and ts.student_user_id = student_achievements.user_id
    and ts.learner_id = student_achievements.learner_id
));
create policy "Teachers read rostered sessions"
on public.student_sessions for select to authenticated
using (exists (
  select 1 from public.teacher_students ts
  where ts.teacher_user_id = (select auth.uid())
    and public.is_approved_teacher((select auth.uid()))
    and ts.student_user_id = student_sessions.user_id
    and ts.learner_id = student_sessions.learner_id
));
create policy "Teachers read rostered mistakes"
on public.student_mistakes for select to authenticated
using (exists (
  select 1 from public.teacher_students ts
  where ts.teacher_user_id = (select auth.uid())
    and public.is_approved_teacher((select auth.uid()))
    and ts.student_user_id = student_mistakes.user_id
    and ts.learner_id = student_mistakes.learner_id
));

-- A dashboard can use this view for a compact student list. Detailed export is
-- obtained by querying the already roster-protected student_* tables.
create or replace view public.teacher_dashboard_students
with (security_invoker = true) as
select
  ts.teacher_user_id,
  ts.student_user_id,
  ts.learner_id,
  ts.added_at,
  sp.display_name,
  sp.student_info,
  p.stars,
  p.streak,
  p.total_attempts,
  p.correct_answers,
  p.highest_unlocked,
  p.adventure_highest_unlocked,
  p.device_updated_at,
  p.updated_at
from public.teacher_students ts
join public.student_progress p
  on p.user_id = ts.student_user_id and p.learner_id = ts.learner_id
left join public.student_profiles sp
  on sp.user_id = ts.student_user_id and sp.learner_id = ts.learner_id;

-- The source device supplies a cryptographically random secret (at least 32
-- characters) over TLS. It may create a package only for its own learner.
create or replace function public.create_student_transfer_package(
  p_learner_id text,
  p_secret text,
  p_expires_at timestamptz default now() + interval '24 hours'
) returns uuid
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_id uuid;
begin
  if auth.uid() is null then raise exception 'Authentication is required'; end if;
  if p_learner_id !~ '^[a-zA-Z0-9_-]{1,20}$' then raise exception 'Invalid learner ID'; end if;
  if char_length(p_secret) < 32 then raise exception 'Transfer secret is too short'; end if;
  if p_expires_at <= now() or p_expires_at > now() + interval '7 days' then
    raise exception 'Transfer expiry must be within seven days';
  end if;
  if not exists (select 1 from public.student_progress p where p.user_id = auth.uid() and p.learner_id = p_learner_id) then
    raise exception 'Learner record not found';
  end if;
  insert into public.student_transfer_packages (source_user_id, learner_id, secret_hash, expires_at)
  values (auth.uid(), p_learner_id, encode(digest(p_secret, 'sha256'), 'hex'), p_expires_at)
  returning id into v_id;
  return v_id;
end;
$$;

-- The replacement device signs in first, then redeems the package. All synced
-- progress, achievements, sessions and mistakes are copied atomically to its
-- new authenticated identity; the package cannot be replayed.
create or replace function public.redeem_student_transfer_package(
  p_package_id uuid,
  p_secret text
) returns text
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_package public.student_transfer_packages%rowtype;
begin
  if auth.uid() is null then raise exception 'Authentication is required'; end if;
  select * into v_package from public.student_transfer_packages where id = p_package_id for update;
  if not found or v_package.redeemed_at is not null or v_package.expires_at <= now()
     or v_package.secret_hash <> encode(digest(p_secret, 'sha256'), 'hex') then
    raise exception 'Invalid, expired, or already-used transfer package';
  end if;
  insert into public.student_progress
  select auth.uid(), learner_id, stars, streak, total_attempts, correct_answers,
    highest_unlocked, adventure_highest_unlocked, completed_sessions,
    session_progress, adventure_stars, status, device_updated_at, now()
  from public.student_progress
  where user_id = v_package.source_user_id and learner_id = v_package.learner_id
  on conflict (user_id, learner_id) do update set
    stars = excluded.stars, streak = excluded.streak, total_attempts = excluded.total_attempts,
    correct_answers = excluded.correct_answers, highest_unlocked = excluded.highest_unlocked,
    adventure_highest_unlocked = excluded.adventure_highest_unlocked,
    completed_sessions = excluded.completed_sessions, session_progress = excluded.session_progress,
    adventure_stars = excluded.adventure_stars, status = excluded.status,
    device_updated_at = excluded.device_updated_at;
  insert into public.student_achievements
  select auth.uid(), learner_id, achievement_key, unlocked, device_updated_at, now()
  from public.student_achievements where user_id = v_package.source_user_id and learner_id = v_package.learner_id
  on conflict (user_id, learner_id, achievement_key) do update set unlocked = excluded.unlocked, device_updated_at = excluded.device_updated_at;
  insert into public.student_sessions
  select auth.uid(), learner_id, session_key, record, device_updated_at, now()
  from public.student_sessions where user_id = v_package.source_user_id and learner_id = v_package.learner_id
  on conflict (user_id, learner_id, session_key) do update set record = excluded.record, device_updated_at = excluded.device_updated_at;
  insert into public.student_mistakes
  select auth.uid(), learner_id, mistake_key, session_key, mode, level, factor_a, factor_b,
    correct_answer, given_answer, hinted, seconds, occurred_at, now()
  from public.student_mistakes where user_id = v_package.source_user_id and learner_id = v_package.learner_id
  on conflict (user_id, learner_id, mistake_key) do update set
    session_key = excluded.session_key, mode = excluded.mode, level = excluded.level,
    factor_a = excluded.factor_a, factor_b = excluded.factor_b, correct_answer = excluded.correct_answer,
    given_answer = excluded.given_answer, hinted = excluded.hinted, seconds = excluded.seconds,
    occurred_at = excluded.occurred_at;
  insert into public.student_profiles
  select auth.uid(), learner_id, display_name, student_info, created_at, now()
  from public.student_profiles where user_id = v_package.source_user_id and learner_id = v_package.learner_id
  on conflict (user_id, learner_id) do update set display_name = excluded.display_name, student_info = excluded.student_info;
  update public.student_transfer_packages
    set redeemed_at = now(), redeemed_by = auth.uid() where id = v_package.id;
  return v_package.learner_id;
end;
$$;

revoke all on function public.create_student_transfer_package(text, text, timestamptz) from public;
revoke all on function public.redeem_student_transfer_package(uuid, text) from public;
grant execute on function public.create_student_transfer_package(text, text, timestamptz) to authenticated;
grant execute on function public.redeem_student_transfer_package(uuid, text) to authenticated;
grant select, insert, update, delete on public.teacher_profiles to authenticated;
grant select, insert, update, delete on public.student_profiles to authenticated;
grant select, insert, update, delete on public.teacher_students to authenticated;
grant select on public.teacher_dashboard_students to authenticated;
