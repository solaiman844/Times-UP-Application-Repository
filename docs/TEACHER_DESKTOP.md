# Times UP Teacher for Windows

The separate desktop entry point is `lib/teacher_main.dart`. The student app
continues to use `lib/main.dart`. Teacher login never uses anonymous student
authentication and stores its session under a separate preference key.

## How data moves

Student app local save → student upload to Supabase → approved teacher download
→ teacher laptop local snapshot → dashboard reads that snapshot.

The dashboard loads its disk cache first. It checks Supabase on startup, every
minute while open, on resume, and when Sync Now is pressed. Each download gets
all roster pages and full learner backup rows before replacing the saved copy.
The Last successful sync time advances only after the disk save succeeds.
Network, permission and disk failures keep the previous successful snapshot.
A missing full student backup is shown as missing detail, not zero performance.
Sync history records the latest 100 attempts. This is polling, not an instant
Realtime subscription; student devices must upload before teachers can download.

The overview fits on one screen. Tap a metric, chart, student, or panel heading
to open its details. Student search, removal, full reports and sync history are
available on the detail pages. Export and sign-out are in the header menu.

The notification bell shows unread student updates detected after a successful
sync. The first download establishes a baseline; later new learners and changed
learning records create alerts. Upload timestamps alone do not create alerts.
The latest 100 notifications and their read state are saved per teacher on the
laptop. Tap an alert to open the student report, or choose Mark all read.

The compact status row shows Online after a successful server download, Offline
when the device has no connection, and Sync unavailable when a request fails
without confirmed disconnection. Tap the row for the full sync details. The
network monitor triggers a sync when the device reconnects.

Data is isolated by Supabase project and teacher account at:

`%LOCALAPPDATA%\MathLabTeacher\<project-host>\teachers\<teacher-user-id>\`

`snapshot.json` is the latest download; `snapshot.previous.json` is its previous
copy. The cache is readable without internet after an earlier sign-in/download.
The Windows user account protects access to this folder; the cache is not
application-encrypted. Use a school-managed Windows account, device encryption,
and a screen lock. Signing out blocks access through the app and retains disk
data for the same teacher's later sign-in. Server permission changes are checked
on the next online sync; they cannot remotely erase an offline laptop.

## Supabase setup

Apply every migration in `supabase/migrations` in filename order.
The app bundles only the public configuration in `config/supabase.public.json`;
use a publishable/anon key, never a service-role key. A different project can be
selected with a build-time config containing SUPABASE_URL and SUPABASE_ANON_KEY.

Create a normal Supabase Auth teacher account using the school's account
provisioning process. Create and approve that account's `teacher_profiles` row
as an administrator (see `SUPABASE_SETUP.md`). The desktop app deliberately
cannot approve its own teacher account. After the automatic-roster migration is
applied, every learner is assigned to every approved teacher on first upload;
existing learners are backfilled. Existing RLS still grants teachers read-only
access through those generated roster rows.

No live schema, account, approval or roster changes are performed by building
this app. See `TEACHER_DASHBOARD_DATA.md` for the payload and reporting rules.

## Build and distribute

Only the BUILD computer needs Flutter, Visual Studio's Desktop development
with C++, a Windows SDK, MSVC redistributable files, and Inno Setup 6.
Enable Windows support there with `flutter config --enable-windows-desktop`.
Windows Developer Mode (or equivalent symlink permission) is also needed on the
BUILD computer so Flutter can link desktop plugins. It is not needed on teacher
laptops running the packaged app.

```powershell
.\scripts\build_teacher_windows.ps1
# Or a portable folder ZIP without the Inno installer:
.\scripts\build_teacher_windows.ps1 -PortableOnly
# Optional different public school configuration:
.\scripts\build_teacher_windows.ps1 -ConfigFile config/supabase.env.json
```

The script stages the complete release folder, includes app-local Visual C++
redistributables, and creates artifacts in `dist/teacher/<build-time>/`.
Distribute `MathLabTeacher-Setup-x64.exe`, or extract the complete portable ZIP
and run MathLabTeacher.exe. Do not copy just the exe: the DLLs and data folder
are required. Windows 10/11 x64 teacher laptops do not need Flutter, Visual
Studio, Inno Setup, a browser, or an installed local database server.
Internet is needed for first sign-in and new downloads, not cached review.
The installer is per Windows user and keeps cached data on upgrade/uninstall.
Unsigned builds may trigger Windows SmartScreen; production distributions
should be signed using the school's code-signing certificate.

CSV reports are saved in the account cache's `exports` folder. Offline caches
are independent on each laptop; another laptop starts empty and downloads its
own copy after the teacher signs in. Copying an installer does not copy cache,
passwords or authentication sessions from the build computer.

Each learner detail page includes class-monitoring metrics, accuracy and
completion graphs for Sessions 1–8, recorded mistakes and hint use. **Save
transfer backup** writes the learner's validated `mathlab-backup` JSON under
the account cache's `exports/students` folder. Move that file to the new phone,
then open **Settings → Import / export complete JSON → Choose JSON file** to
merge the learner's answers, session records, unlocks and adventure progress.
