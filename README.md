# RepLog

Offline Android workout logbook. Train. Log. Repeat.

## Project

Actual working directory: `D:\Work\RepLog`.
Flutter used: `D:\SDKs\flutter-3.38.9\bin\flutter.bat` (Flutter 3.38.9 / Dart 3.10.8).
Android SDK: `%LOCALAPPDATA%\Android\Sdk`; compile/target SDK 36, minimum SDK 24.
Java: Microsoft OpenJDK 17. Dependencies are pinned in `pubspec.lock`.

## Use

1. Create a profile; choose units, mode and default bar weight.
2. Open Today and choose Start workout. Select categories or exercises.
3. Adjust the suggested values; confirm each performed working set. The app saves changes locally.
4. Finish the workout. Unchecked targets do not enter history or progress.
5. Use the workout menu to save a reusable template. Apply it to an empty date from Today.
6. Customize Progress to pin exercises. Use More for the exercise library, profile preferences, memberships, reminders and exports.

Advanced mode exposes drops/supersets; Expert adds tri-sets and giant sets. Circuits can be enabled independently. Weight labels distinguish per-side plates and per-dumbbell entry from total calculated load. Profiles, library definitions and historical snapshots remain separate.

## Build and check (PowerShell)

```powershell
& 'D:\SDKs\flutter-3.38.9\bin\flutter.bat' --no-version-check pub get
& 'D:\SDKs\flutter-3.38.9\bin\dart.bat' format --output=none --set-exit-if-changed lib test integration_test
& 'D:\SDKs\flutter-3.38.9\bin\flutter.bat' --no-version-check analyze
& 'D:\SDKs\flutter-3.38.9\bin\flutter.bat' --no-version-check test --concurrency=1
& 'D:\SDKs\flutter-3.38.9\bin\flutter.bat' --no-version-check build apk --release
```

Release output: `build\app\outputs\flutter-apk\app-release.apk`.

The project uses a locally generated RSA release signing key in `android/replog-release.jks`, with credentials in `android/key.properties`. Both are excluded from Git. Preserve these private files to sign compatible updates. This is an installable locally signed build, not a Play Store publication. On another development machine, provide an equivalent key.properties configuration; do not commit signing credentials.

Kotlin incremental compilation is disabled to avoid the Windows cross-drive source-cache error (project on D:, Pub cache on C:). Gradle uses two workers and a 3 GB heap to avoid exhausting this machine during Android builds.

## Data and security

SQLite is stored in Android's private app directory. Optional device credentials/biometrics gate app access. The local SQLite database itself is not encrypted. Android automatic backup and screenshots are disabled. The release app has no Internet permission.

Exports may be password-encrypted (PBKDF2-HMAC-SHA256, 210000 iterations; AES-256-GCM), or readable JSON after an explicit warning. Backups include locally selected images. Lost backup passwords cannot be recovered. Import validates before writing and creates independent copies with remapped IDs; it never silently merges or overwrites existing records. Repeat imports create additional copies deliberately.

Reminders are opt-in, generic on the lock screen, inexact, and subject to Android power restrictions. Workout reminders cover a rolling 30-day window refreshed on launch and relevant actions. Membership reminders cover the next due date. Permission denial does not affect workout logging.

## Documentation

- `docs/MVP.md`: reconstructed locked requirements.
- `docs/BUSINESS_RULES.md`: calculations, validations and conservative decisions.
- `docs/ARCHITECTURE.md`: layers and implementation choices.
- `docs/DATABASE.md`: schema and aggregate structure.
- `docs/DESIGN_SYSTEM.md`: carbon/lime UI and branding status.
- `docs/RELEASE_STATUS.md`: actual verification, limits and outstanding work.

The approved raw-iron artwork was not accessible from the referenced conversation. The current RL vector icon is a temporary replacement. Manrope is bundled under its OFL license. Test screenshots contain synthetic data and are not preloaded in the APK.
