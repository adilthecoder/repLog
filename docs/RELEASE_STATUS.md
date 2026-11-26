# RepLog release status

Latest update: see `RELEASE_1_1.md` for the simplified interface, signed 1.1.0 APK and physical Pixel 5 upgrade verification. The report below records the original 1.0 release.

Prepared 2026-11-25. This report distinguishes implemented behavior from verification and remaining limitations. The earlier MVP writing block and approved raster artwork were not present in the retrievable conversation, so the five specification documents reconstruct the explicit decisions rather than claiming to reproduce a missing file verbatim.

## Implemented

- Flutter Android application at `D:\Work\RepLog`; local Git repository; Drift SQLite, Riverpod providers and GoRouter.
- Offline profiles with kg/lb units, training modes, circuit override, default bar and archival.
- Shared exercise/category library, built-in definitions, custom entries, many-to-many membership, optional local images, search and archival.
- Date-based plans and quick logging, saved drafts, prior-performance prefill, duplicate sets, direct numeric entry and step controls, confirmation of individual/all sets, notes, editing and deletion.
- All eight measurement types, weight conventions, workout/exercise bar overrides, immutable exercise snapshots, drop stages and grouped rounds for supersets/tri-sets/giant sets/circuits.
- Templates from a workout or draft, repeat previous workout, application to an empty date without carrying performance flags.
- Daily timeline including unrecorded/rest/skipped/planned/in-progress/completed; month navigation and date/category/exercise filters. Backdated entries remain visible even before profile creation.
- Pinned exercise progress, load/reps/volume/duration/distance metrics and personal best values. Different bar/equipment signatures are separated; assisted comparisons match repetition counts.
- Optional memberships, retained old memberships, scheduled billing anchors, payment history and undo.
- Profile-specific opt-in local planning/recording/membership reminders with generic text and suppression of already completed/rest/planned days.
- Profile/date-range/full export; optional password encryption; validated transactional import as copies with remapped references; images included.
- Optional device credential/biometric access gate, disabled Android automatic backups and screenshots, no production Internet permission.
- Bundled Manrope weights and carbon/lime interface; temporary vector RL icon and native launch background.

## Conservative implementation choices and limitations

- One workout aggregate per profile/date. Sets and segments are typed JSON aggregates inside indexed relational Drift tables, rather than separate SQL rows per segment.
- Import offers independent copies or cancellation. It does not merge individual workouts into an existing profile or silently replace records. Repeated imports intentionally create additional copies.
- Workout reminders have a rolling 30-day scheduling horizon, renewed when the app opens or relevant settings/actions change. Reboot rescheduling is configured, but delivery under real-device battery restrictions still requires field testing.
- The app lock protects in-app access; the SQLite database is not encrypted. Export encryption is separate. No separate credentials per profile.
- Progress pins persist; the selected metric/filter is currently a view choice and resets when that view is recreated. Pace-at-fixed-distance comparisons are not included.
- Custom images can be selected, resized and removed; there is no interactive cropping editor. The built-in library uses icons rather than anatomical illustrations.
- The approved raw-iron icon/splash artwork remains unavailable. Current branding is explicitly temporary.
- No physical Android handset was available in this session. OS credential prompts, gallery/file-provider edge cases, long-term reminder delivery, battery optimization and large personal datasets need real-device acceptance testing.
- A local signing key is generated and excluded from Git. Preserve `android/replog-release.jks` and `android/key.properties` privately for future compatible updates. No store upload was performed.

## Verification

Verified on 25 November 2026 using Flutter 3.38.9 / Dart 3.10.8 and Android API 36 emulator:

- Formatting: 14 Dart files, no remaining formatting changes.
- Static analysis: no issues found.
- Automated suite: 18 domain, storage, encryption/import, widget and visual tests passed.
- Android integration: profile creation, exercise selection, working-set confirmation, completion and reopening passed with airplane mode enabled.
- Release build: succeeded; locally signed universal APK, version 1.0.0+1, minimum Android 7.0 (API 24).
- APK signature: verified, v2 signing, RSA 3072 local release certificate. No production INTERNET permission.
- Exact release APK installed successfully on the API 36 emulator. Created ReleaseQA profile and completed one bench-press set (20 kg total × 10 reps = 200 kg·reps), force-stopped and cold-started the app. Profile and completed workout persisted. No AndroidRuntime/Flutter error was logged during this release check.
- A transient emulator System UI not responding dialog appeared after compilation; dismissing it restored normal operation. No corresponding RepLog crash occurred. A physical handset has not been tested.
- Visual review: profiles, today, workout and progress screens with bundled Manrope; narrow-screen widget checks passed.

APK path: `D:\Work\RepLog\build\app\outputs\flutter-apk\app-release.apk`

SHA-256: `AAAB96FF25B402B85B4E7D7751A0142E4ED6587C6B23C8C889B1694060710490`

Certificate SHA-256: `ea3e26ac57b3c23164f7db0c67c4be7d31a3444c849bf3698e3d5f73b0a67425`

The APK contains no synthetic profiles or workout data; verification data exists only in the test emulator. Test/build logs remain in the ignored local `work/` directory. This is a usable tested first release, with the limitations listed above; it is not a claim that every original specification detail is complete.
