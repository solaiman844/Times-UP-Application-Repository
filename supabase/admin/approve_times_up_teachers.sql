-- Run once in the Supabase SQL Editor as the project administrator.
-- The Auth accounts must already exist. This script is safe to run again.

do $$
declare
  missing_emails text;
begin
  select string_agg(requested.email, ', ' order by requested.email)
  into missing_emails
  from (
    values
      ('zyzabeed3a@gmail.com'),
      ('florenithbeed3a@gmail.com'),
      ('tryceebeed3a@gmail.com')
  ) as requested(email)
  where not exists (
    select 1
    from auth.users account
    where lower(account.email) = requested.email
  );

  if missing_emails is not null then
    raise exception
      'Create these accounts in Authentication > Users first: %',
      missing_emails;
  end if;

  insert into public.teacher_profiles (user_id, display_name, is_approved)
  select
    account.id,
    case lower(account.email)
      when 'zyzabeed3a@gmail.com' then 'Zyza'
      when 'florenithbeed3a@gmail.com' then 'Florenith'
      when 'tryceebeed3a@gmail.com' then 'Trycee'
    end,
    true
  from auth.users account
  where lower(account.email) in (
    'zyzabeed3a@gmail.com',
    'florenithbeed3a@gmail.com',
    'tryceebeed3a@gmail.com'
  )
  on conflict (user_id) do update
  set display_name = excluded.display_name,
      is_approved = true;
end
$$;

select
  account.email,
  profile.display_name,
  profile.is_approved
from public.teacher_profiles profile
join auth.users account on account.id = profile.user_id
where lower(account.email) in (
  'zyzabeed3a@gmail.com',
  'florenithbeed3a@gmail.com',
  'tryceebeed3a@gmail.com'
)
order by account.email;
