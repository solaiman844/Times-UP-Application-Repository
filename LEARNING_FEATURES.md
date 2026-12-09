# MathLab learning features

The app keeps the existing lib/src feature folders and uses StatefulWidget, small shared widgets, and SharedPreferences. No new Dart packages or large media assets were added.

## Where to start

- Home → TRAINING: starting check, times tables, tricky facts, levels, solver, box model, progress check, rewards, and teacher dashboard.
- Home → MINI GAMES: falling numbers, beat the clock, and matching cards.
- Settings: menu music, volume, sound effects, optional English/Filipino voice prompts.
- Training → For teachers: load/create a local learner ID and export that learner's answers.

## Learning rules

- Pre/post checks use the same fixed 12-item blueprint, spanning all four levels. No hints or correctness feedback are shown during a check. Only completed checks appear as assessment scores.
- These are informal classroom checks, not validated diagnostic instruments. The four basic facts sampled cannot diagnose every fact in the 1–12 tables; further play builds the weak-fact history.
- The first level below 80% on the pre-test is the suggested starting level. Practice still starts at level 1 and earns unlocks sequentially.
- A practice set is mastered at 8 correct, unassisted answers in its latest 10 attempts. Both regrouping sets unlock the next level. Earned unlocks remain unlocked.
- Regrouping checks include both digit multiplication and adding partial products.
- Level 4 uses 3-digit × 2-digit numbers, so its maximum is 999 × 99 = 98,901, within the requested 1,000,000 cap.
- Weak facts gain two priority points for a missed/assisted answer and lose one for an independent correct answer. The five highest-priority facts rotate during practice.
- Two-minute games end with a rest reminder. Assessments pause for a rest after two minutes without discarding progress. App background time is excluded.
- Stars reward independent correct answers. Matching-card corrections after a hint are recorded as assisted.

## Local data and CSV

Each learner ID has its own local attempts, completed sessions and unlocks. Changing IDs does not erase another learner. Dates use device time. Clearing app data or uninstalling removes local progress; export CSV for a separate copy.

CSV records learner ID, session, mode, completed status, date, level, operands, expected/submitted answers, correctness, hints and active answer time. The dashboard averages all recorded attempts and includes assisted answers; exported data lets researchers filter these. Matching measures each pairing attempt, so its time should be analyzed separately from number-pad responses.

Android Save CSV uses the system document picker. Copy CSV is a fallback on other platforms. Google Sheets can import the CSV; direct Google account sync is not included. No account, advertising, analytics, or external links are added to the learner screens. Android cloud backup is disabled.

## Android voice and platform requirements

The minimum Android version is 8.0 (API 26). Voice uses Android TextToSpeech with an installed, non-network English or Filipino/Tagalog voice. Availability depends on the device's voice engine and installed language data; Try voice reports unavailable voices. Visual prompts always work. Speech is optional and defaults off. This does not translate the full interface.

Android reference used for offline voice selection:
https://developer.android.com/reference/android/speech/tts/TextToSpeech.Engine

Stop and rebuild the app after these changes: hot reload alone does not register the native voice/export channel.

## Verification

Run:

    flutter analyze --no-pub
    flutter test --no-pub
    flutter build apk --debug --no-pub

Automated coverage includes question ranges/regrouping, carries/placeholder zero, mastery and persistent unlocks, separate learner storage, weak-fact scheduling, CSV escaping, answer submission and small-screen layouts.

On an Android device, also check: music off/on and volume, each voice language, cancelling/saving CSV, airplane mode, app background/resume, learner switching after relaunch, and readability with enlarged text. APK size and low-end phone performance require an actual Android build/device measurement.