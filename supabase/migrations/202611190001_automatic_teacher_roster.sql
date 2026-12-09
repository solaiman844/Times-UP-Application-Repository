-- MathLab uses one shared class roster: every approved teacher can review every
-- learner that has uploaded progress. This removes manual UUID/learner-ID entry.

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
  on conflict do nothing;
  return new;
end;
$$;

drop trigger if exists mathlab_enroll_synced_student on public.student_progress;
create trigger mathlab_enroll_synced_student
after insert on public.student_progress
for each row execute function public.mathlab_enroll_synced_student();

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
    on conflict do nothing;
  end if;
  return new;
end;
$$;

drop trigger if exists mathlab_enroll_approved_teacher
on public.teacher_profiles;
create trigger mathlab_enroll_approved_teacher
after insert or update of is_approved on public.teacher_profiles
for each row execute function public.mathlab_enroll_approved_teacher();

-- Backfill both sides immediately: students who already synced become visible
-- to teachers who were approved before this migration was applied.
insert into public.teacher_students (
  teacher_user_id,
  student_user_id,
  learner_id
)
select tp.user_id, sp.user_id, sp.learner_id
from public.teacher_profiles tp
cross join public.student_progress sp
where tp.is_approved
on conflict do nothing;

revoke all on function public.mathlab_enroll_synced_student() from public;
revoke all on function public.mathlab_enroll_approved_teacher() from public;
