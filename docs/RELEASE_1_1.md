# RepLog 1.1 - simpler everyday logging

## What changed

- Four main destinations: Today, History, Progress and More.
- Today has one primary workout button. Other day options contains date selection, rest and skipped status.
- Templates and repeat-last-workout are under Use a saved workout.
- More contains profile preferences and the exercise library. Memberships and backup actions are collapsed until opened.
- Profile setup initially shows name and units. Training preferences contains mode, bar weight, circuits and profile management options.
- Workout options contains grouping and Save for later. Future dates use Save for later as the primary action. Finish workout is enabled once a working set is recorded.
- Exercise More contains confirmation of all sets, notes, bar weight and removal. Add working set stays visible.
- Confirmed sets show compact summaries. Tap Recorded / edit to unconfirm, correct the values and confirm again.
- Direct numeric entry opens a numeric keyboard.

## Data and compatibility

No database schema changes. Existing local records and exercise snapshots are preserved. No accounts, backend or synchronization were introduced. This release uses the original release signing identity and Android package, with version 1.1.0+2.

Install this APK as an update over the previous RepLog APK. Do not uninstall the existing app to update it: uninstalling removes local records. Backup tools are under More > Backup & restore.

## Checks

- Formatting completed and static analysis found no issues.
- 19 automated tests passed, including navigation to the relocated library, hidden advanced setup options, correcting a confirmed set and preventing future performance logging.
- Visual inspection covered Today, workout logging, Progress, More and profile preferences.
- Release APK built successfully and its signature verified against the original release certificate.
- Physical device: Pixel 5, Android 13, tested 26 November 2026 over wireless debugging.
- Installed version 1.1.0+2 over version 1.0.0+1 without uninstalling. Existing visible profile entry and workout count matched before and after the upgrade and after QA.
- In a separate RepLog-QA-1.1 profile: created a workout, added Bench Press, changed per-side plates to 2.5 kg, confirmed 10 reps, reopened the compact recorded set, corrected to 11 reps and finished. The session recorded 25 kg total load and 275 kg-reps.
- Force-stopped and reopened the app: the completed test workout remained. Checked History, Progress, More, the relocated exercise library and returning to More.
- Archived the test profile after testing. It remains available under Show archived profiles; no original workout records were edited.
- No AndroidRuntime/Flutter errors appeared in the checked current-app process log. Biometrics, reminder delivery, backup providers and every advanced technique were not re-tested on this phone.

APK SHA-256: `45779100DC93D52D877A982D5044BE994F31B4B46495BE733A7A8CD5835A0504`

The first packaging attempt failed because generated Android registration retained a test-only plugin. Rebuilding with dependency/plugin regeneration resolved the failure. The delivered artifact is from the successful release build.
