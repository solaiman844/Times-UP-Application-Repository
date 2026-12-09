-- Persist teacher roster removals without deleting a learner's learning data.
-- Automatic enrollment respects these exclusions on future syncs/backfills.

create table if not exists public.teacher_student_exclusions (
  teacher_user_id uuid not null
    references public.teacher_profiles(user_id) on delete cascade,
  student_user_id uuid not null,
  learner_id text not null,
  removed_at timestamptz not null default now(),
  primary key (teacher_user_id, student_user_id, learner_id),
  foreign key (student_user_id, learner_id)
    references public.student_progress(user_id, learner_id) on delete cascade
);

alter table public.teacher_student_exclusions enable row level security;

create policy "Teachers manage their roster exclusions"
on public.teacher_student_exclusions for all to authenticated
using (
  teacher_user_id = (select auth.uid())
  and public.is_approved_teacher((select auth.uid()))
)
with check (
  teacher_user_id = (select auth.uid())
  and public.is_approved_teacher((select auth.uid()))
);

grant select, insert, update, delete
on public.teacher_student_exclusions to authenticated;

create or replace function public.remove_student_from_teacher_roster(
  p_student_user_id uuid,
  p_learner_id text
)
returns void
language plpgsql
security invoker
set search_path = public
as $$
begin
  if not public.is_approved_teacher((select auth.uid())) then
    raise exception 'Approved teacher access is required';
  end if;

  insert into public.teacher_student_exclusions (
    teacher_user_id,
    student_user_id,
    learner_id
  )
  values ((select auth.uid()), p_student_user_id, p_learner_id)
  on conflict (teacher_user_id, student_user_id, learner_id)
  do update set removed_at = now();

  delete from public.teacher_students
  where teacher_user_id = (select auth.uid())
    and student_user_id = p_student_user_id
    and learner_id = p_learner_id;
end;
$$;

revoke all on function public.remove_student_from_teacher_roster(uuid, text)
from public;
grant execute on function public.remove_student_from_teacher_roster(uuid, text)
to authenticated;

create or replace function public.mathlab_enroll_synced_student()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.teacher_students (
    teacher_user_id,
    student_user_id,
    learner_id
  )
  select tp.user_id, new.user_id, new.learner_id
  from public.teacher_profiles tp
  where tp.is_approved
    and not exists (
      select 1
      from public.teacher_student_exclusions exclusion
      where exclusion.teacher_user_id = tp.user_id
        and exclusion.student_user_id = new.user_id
        and exclusion.learner_id = new.learner_id
    )
  on conflict do nothing;
  return new;
end;
$$;

create or replace function public.mathlab_enroll_approved_teacher()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.is_approved then
    insert into public.teacher_students (
      teacher_user_id,
      student_user_id,
      learner_id
    )
    select new.user_id, sp.user_id, sp.learner_id
    from public.student_progress sp
    where not exists (
      select 1
      from public.teacher_student_exclusions exclusion
      where exclusion.teacher_user_id = new.user_id
        and exclusion.student_user_id = sp.user_id
        and exclusion.learner_id = sp.learner_id
    )
    on conflict do nothing;
  end if;
  return new;
end;
$$;
