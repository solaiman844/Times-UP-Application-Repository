# Supabase sync setup

For the separate Windows teacher application, local offline cache, teacher
sign-in and installer build instructions, see [Teacher desktop](docs/TEACHER_DESKTOP.md).

For the complete export/import payload, reporting rules and teacher roster
queries, read [Teacher dashboard data contract](docs/TEACHER_DASHBOARD_DATA.md).
An importable demonstration file is [import-example.json](docs/import-example.json).

MathLab always saves progress locally first. The connected project's URL and
publishable key are bundled in `config/supabase.public.json`, so Sync now works
in ordinary `flutter run` and APK builds. The app remains usable offline.

## 1. Apply the database migration

Run the migrations in filename order in the Supabase SQL editor, or apply them
with the Supabase CLI. The second migration adds the central teacher dashboard,
student information, and secure device-transfer support.

In **Authentication → Sign In / Providers → Anonymous**, turn on anonymous
sign-ins and click **Save**. This is required even when the tables already exist.
The migration enables row-level security, and each anonymous app installation
can only access its own rows.

## 2. Build the connected app

The bundled configuration contains a client publishable key, never a service-role
key. For a different project, update the bundled configuration or override both
values with `--dart-define-from-file=config/supabase.env.json`.

Run or build with:

```powershell
flutter run --dart-define-from-file=config/supabase.env.json
flutter build apk --dart-define-from-file=config/supabase.env.json
```

The build defines are optional for this project's normal builds. Install a
rebuilt app to pick up the sync changes; an already-installed APK will not
automatically acquire the new configuration.

## 3. Upload and find the data

Open **Profile → Sync data → Sync now**. Manual sync queues every learner saved
on the device, including data saved before Supabase was connected. It uploads
in batches and shows success only after Supabase returns the saved records for
every table. Errors stay visible and failed snapshots remain queued for retry.

In your Supabase project's **Table Editor**, open the following tables. Filter
by `user_id` and `learner_id` using the roster identity on the Sync data screen.

| Table | Data |
| --- | --- |
| `student_profiles` | Student name and gender selection |
| `student_progress` | Scores, accuracy, unlocked levels, completion and status |
| `student_achievements` | Each achievement and unlock state |
| `student_sessions` | Activity records, all answers and the complete learner backup |
| `student_mistakes` | Incorrect multiplication attempts, answers, hints and time |

In `student_sessions`, keys beginning with `answer:` contain each correct or
incorrect response in `record`, including the real expected answer for digit
and partial-product questions. `record:` keys contain complete activity records;
`learning:` keys contain completion progress. The `learner-backup:v1` row has
the latest full JSON backup in its `record` column. Export that JSON object to
use the app's existing JSON import flow, including the student's name/profile.
Device preferences and authentication tokens are not included in backups.

For an optional live check after enabling anonymous sign-ins:

```powershell
flutter test test/supabase_live_sync_test.dart --dart-define=RUN_LIVE_SUPABASE_SYNC=true
```

This creates a synthetic learner named `Sync check (test data)` with learner ID
`sync-check`, checks all five tables through the authenticated student API, and
checks that an unauthenticated client cannot read the student's progress. The
sample remains visible in Table Editor. Ordinary tests skip this live check.

## Synced data

- `student_progress`: score/status, levels, streak, and session progress
- `student_achievements`: current achievement unlock state
- `student_sessions`: saved activity and assessment session records
- `student_mistakes`: every incorrect answer, linked to its session

The `student_sessions` row with `session_key = 'learner-backup:v1'` contains
the complete JSON learning dataset, including correct practice answers,
curriculum responses and archived drafts. Use it for complete dashboard
detail; `student_mistakes` contains legacy practice mistakes only.

## Teacher dashboard and replacement devices

`202611050001_teacher_dashboard_and_student_transfer.sql` adds the following
without exposing a student's data to every authenticated user:

- `student_profiles`: a display name and minimal school-approved student info
  for a learner record.
- `teacher_profiles` and `teacher_students`: the shared class roster. A school
  administrator must approve a teacher profile before it can read students.
  The automatic-roster migration assigns every synced learner to every approved
  teacher; teachers cannot change student learning records.
- `teacher_dashboard_students`: a row-level-security-protected dashboard view.
- `teacher_student_exclusions`: teacher-specific roster removals. Removing a
  student hides that learner from the teacher permanently without deleting the
  learner's progress, answers, or backup data. Automatic enrollment respects
  the removal.
- one-time transfer packages: a replacement device can restore all cloud
  progress, achievements, sessions, mistakes, and profile data with a package
  ID plus a 32+ character secret. Packages expire within seven days and can be
  redeemed only once.

The Flutter client now uploads `student_profiles`. The automatic-roster
migration populates `teacher_students` when a learner first syncs and backfills
existing learners. The two transfer RPCs remain available for future
transfer-code UI. The migration intentionally does not treat a nickname as a
password.

Approve a verified teacher account through a trusted server using the
service-role key, or in the Supabase SQL editor:

```sql
update public.teacher_profiles
set is_approved = true
where user_id = '<teacher-auth-user-id>';
```

Pending snapshots are retried when connectivity changes, when the app resumes,
every two minutes while the app is running, and when Sync Data is pressed.

