# MathLab teacher dashboard data contract

Use **Settings > IMPORT / EXPORT DATA > SAVE JSON BACKUP** for the full learning dataset of the active learner. Android opens the system file picker. **COPY JSON BACKUP** works on other platforms; save the copied text as UTF-8 JSON. The sample `import-example.json` contains demonstration records, not real student data.

## Import into the student app

1. Open Settings > Import / Export Data.
2. Choose a JSON file on Android, or paste its contents into the text field.
3. Validate Data. Review the learner ID, practice answer count and session record count.
4. Merge Imported Data. If it belongs to another learner, the current learner remains selected. Use Open Imported Learner instead to merge and select that learner.
5. Sync Data queues the merged records for the configured cloud project.

Required format: `mathlab-backup`, version `1`. Maximum UTF-8 size: 4 MiB. No ZIP, CSV, SQL, credentials or raw Supabase table dump is accepted by the app importer. JSON exports contain one learner at a time; repeat for each learner. CSV is a separate spreadsheet report and includes only the legacy practice-mode attempts.

A repeated import does not duplicate identical practice answers or session record IDs. Unlocked levels, activity progress and adventure stars take the larger value. Completed session IDs are unioned. For an existing session record ID, the device's existing record wins. Imported drafts are deliberately not activated: existing in-progress work remains on the device. Drafts are still included in JSON exports for archival/reporting. Audio/graphics preferences and authentication tokens stay on the device. Optional student profile information is restored for the imported learner and is also synced to `student_profiles`.

## Exact JSON fields

See `import-example.json` for a complete accepted payload. Keep these names and case.

| Field | Type / meaning |
| --- | --- |
| `format` | Required string: `mathlab-backup` |
| `version` | Required integer: `1` |
| `learner` | Required ID: 1–20 ASCII letters, digits, `_` or `-` |
| `exportedAt` | Export timestamp in ISO 8601 UTC; informational |
| `data.attempts` | Required array of practice-mode answer objects |
| `data.studentProfile` | Optional object: `name` string of up to 100 characters; `gender` is `boy`, `girl`, `prefer_not_to_say`, or empty string |
| `data.completed` | Required array of completed practice session ID strings |
| `data.highestUnlocked` | Required integer 1–4, legacy practice levels |
| `data.adventureHighestUnlocked` | Required integer 1–40 |
| `data.adventureStars` | Required object: string level keys `1`–`40`, integer values 1–3 |
| `data.sessionProgress` | Required object: string session keys `1`–`8`, integer values 0–5 |
| `data.sessionRecords` | Required array of completed curriculum activity/group records |
| `data.sessionDrafts` | Required object, keyed by internal activity ID; archive only on import |

Every practice attempt has integer `a`, `b`, `level`, integer-or-null `given`, nonnegative numeric `seconds`, nonempty string `mode`, nonempty string `session`, ISO 8601 `date`, and boolean `hinted`. Factors must be positive, product <= 1,000,000, level 1–4; a non-null given answer must be 0–1,000,000. Correctness is `given == a * b`. A null answer is a timeout/unanswered item. Timestamp + answer content identifies a practice record; preserve values when re-exporting.

A curriculum record requires nonempty string `id` and integer `session` 1–8. Other fields depend on the activity:

| Field | Meaning |
| --- | --- |
| `sector` | `diagnostic`, `learn`, `explore`, `simulate`, `play`, or `individual-exit` |
| `level` | Optional group difficulty `easy`, `average`, `hard`, or null |
| `date` | Optional ISO 8601 activity completion timestamp |
| `seconds` | Activity duration in seconds |
| `points`, `hints` | Activity game points and hint count; these are not the same as profile stars |
| `answers` | Array of responses described below |
| `problems`, `choiceSeed` | Diagnostic/play attempt's saved question list and answer-choice shuffle seed |
| `simulation` | Session 2 Simulate snapshot: `model` (`array`, `line`, `grouping`), `first`, `second`, and `product`; exploratory state, not a scored response |
| `group`, `members`, `pupil` | Optional group metadata, potentially personally identifying |
| `scope` | `group-member` marks a per-member copy of group answers |
| `answer`, `correct`, `explanation` | Individual exit check uses these at record level; current exit problem is 24 × 12 = 288 |

Curriculum responses use `answer` (learner answer), `expected` (correct answer), `correct` (boolean scoring result), `hinted`, and `seconds`. They also carry `item` (zero-based index into that attempt's saved `problems` list) or `page` (zero-based workshop page). Learn responses may have `practiceItem` (zero-based generated problem serial), `prompt`, `a`, and `b`. New diagnostic/play records include `prompt`, `explanation`, `masked`, `firstPartial`, `secondPartial`, `boxInputs`, and `diagonalInputs`. Older records without `problems` use the original fixed curriculum order; recover their prompt using the legacy curriculum banks where available. Preserve additional fields such as `previousAnswers` and `roleIndex` rather than dropping them.

Each session has 30 distinct Diagnostic, Play and Learn problems; each group difficulty also has 30. New attempts randomly select 5 diagnostic questions, 5 square-method Play questions, 10 other individual Play questions, or 20 group questions, without duplicates within the round. Learn keeps three practice checks per lesson page and shuffles its 30-problem bank. Simulate challenges also shuffle a 30-problem bank. Fixed teaching examples remain tied to their explanations. Drafts retain the selected problems and choice seed so resuming an unfinished attempt keeps its questions. A retry draws a fresh round. Question snapshots contain bilingual `prompt`, `hint`, `explanation`, `answer`, and optional `a`, `b`, `masked`, and `choices` fields.

**Do not recompute a curriculum expected answer from a × b.** Some questions ask for a missing digit/factor or a partial product. A correct final product can still have `correct: false` when intermediate grid/partial-product inputs are wrong. Use the stored `correct` flag. Record-level group-member copies repeat group answers: exclude `scope: group-member` from aggregate answer counts, while retaining them for per-pupil group reports. Count individual-exit records separately. Practice attempts and curriculum records are distinct sources; both are required for full reports.

Timing differs by source: practice `seconds` is per question; curriculum response `seconds` is elapsed activity time at submission, and record `seconds` is the whole activity duration. Do not average curriculum cumulative timestamps as per-question durations. Differences can be calculated only when response ordering/timing is complete.

## Dashboard reporting rules

- Total answers: practice attempts + curriculum responses, excluding duplicated group-member copies, plus individual exit checks.
- Correct answers: practice `given == a*b`, curriculum stored `correct == true`.
- Accuracy: correct / total; use zero when there are no responses. Mistakes: total minus correct.
- Eight-session completion: sum `sessionProgress` values out of 40 activities. Values map to Diagnostic=1, Learn=2, Explore=3, Simulate=4, Play=5. A value of 3 means the first three are complete.
- Display order of sessions: 1, 2, 3, 4, 5, 6, 7, 8. Store their original numeric IDs.
- Practice stars: number of correct, unhinted practice attempts. Adventure stars: best stored star count per adventure level. Curriculum game points are reported separately.
- Streak and practice mastery are calculated by the app. For authoritative current values use the cloud progress row. Do not infer them from curriculum points.
- Keep incomplete drafts separate from completed reports. New retries must retain history; do not erase original wrong answers.

## Live Supabase dashboard setup

Verified on 2026-11-05: the currently connected project's public authentication settings report anonymous student sign-ins disabled. A project owner must enable **Authentication > Sign In / Providers > Anonymous Sign-ins** and save. Student uploads cannot authenticate until this is enabled. This is a server setting; rebuilding the APK cannot enable it.

Apply both repository migrations in filename order:

1. `supabase/migrations/202611020001_offline_progress_sync.sql`
2. `supabase/migrations/202611050001_teacher_dashboard_and_student_transfer.sql`

Enable Supabase anonymous sign-ins for student installations. The current project bundles its publishable client configuration in `config/supabase.public.json`. For a different project, configure the student app with the same project's `SUPABASE_URL` and publishable/anon `SUPABASE_ANON_KEY`, using `config/supabase.env.example.json` as the template. Never put a service-role key in the Flutter client or dashboard browser bundle.

Build the student app with:

```powershell
flutter build apk --dart-define-from-file=config/supabase.env.json
```

The dashboard needs a normal Supabase Auth teacher account. Create its `teacher_profiles` row with the teacher user ID and display name. A trusted administrator must approve it; the browser cannot self-approve. With `202611190001_automatic_teacher_roster.sql` applied, each synced learner is assigned automatically to every approved teacher and existing learners are backfilled.

Run these statements in the Supabase SQL editor as an administrator, replacing the example parameters:

```sql
insert into public.teacher_profiles (user_id, display_name)
values ('<teacher-auth-user-uuid>', '<teacher-display-name>')
on conflict (user_id) do update set display_name = excluded.display_name;

update public.teacher_profiles set is_approved = true
where user_id = '<teacher-auth-user-uuid>';

```

The student must sync at least once so its `student_progress` row exists. Read as the signed-in approved teacher; row-level security restricts results to the generated roster:

```javascript
// `supabase` is the dashboard's authenticated Supabase client.
const { data: students, error } = await supabase
  .from('teacher_dashboard_students')
  .select('*');
if (error) throw error;

// Full detail, including every correct answer, wrong answer and draft.
const { data: snapshot, error: detailError } = await supabase
  .from('student_sessions')
  .select('record,device_updated_at')
  .eq('user_id', selected.student_user_id)
  .eq('learner_id', selected.learner_id)
  .eq('session_key', 'learner-backup:v1')
  .maybeSingle();
if (detailError) throw detailError;
const backup = snapshot?.record; // Same format as the file importer.
```

The special `learner-backup:v1` row uses the existing `student_sessions.record` JSONB column; no third migration is needed. Older app versions do not upload this row: sync once with the updated app. Show a missing-detail state rather than treating missing snapshots as zero performance. Paginate roster lists as the class grows. All query errors should remain visible in the dashboard.

| Table / view | Dashboard purpose |
| --- | --- |
| `teacher_dashboard_students` | Roster with current summary, display name and student info |
| `student_progress` | Totals, status, practice/adventure unlocks, session progress, streak, stars |
| `student_profiles` | Display name and student info synced from device onboarding |
| `student_achievements` | Achievement keys and unlocked flags |
| `student_sessions` | `answer:<key>` individual response rows, `record:<id>` activity rows, `learning:<n>` progress rows, and `learner-backup:v1` full dataset |
| `student_mistakes` | Legacy practice mistakes only; use the full snapshot for curriculum mistakes |

Do not combine the special snapshot with the `record:<id>` or `answer:<key>` rows in counts: they repeat the same answers and session records. Upserts use the tables' composite keys. Do not bulk-import anonymous JSON directly into tables with guessed user IDs. For a file-based teacher dashboard, ingest the JSON into its own local/reporting store, select an explicit roster student, and keep the imported source and import time. For authenticated cloud progress, use the app's import and sync path.

Sync saves on the student device first, then retries when online, on resume, periodically and on Sync Data. The included student-app TeacherDashboardScreen remains a local device report. A separate Windows frontend now starts at `lib/teacher_main.dart`: it provides teacher login, automatic shared-roster downloads, per-teacher local snapshots, offline review and sync history. See [Teacher desktop setup and packaging](TEACHER_DESKTOP.md). Applying migrations, approving teachers, building a signed installer and live school-account testing are deployment tasks, not accomplished by editing source.

The existing cloud transfer RPCs are separate from this JSON importer. They do not automatically restore SharedPreferences or activate a learner in the app. Use JSON export/import for the implemented portable progress flow.
