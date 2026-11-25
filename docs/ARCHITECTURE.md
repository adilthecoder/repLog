# Architecture

Flutter/Dart Android application, Riverpod for application state, GoRouter navigation, Drift/SQLite persistence, local notifications, local_auth and secure storage. Manrope is bundled; no runtime font fetches. No production INTERNET permission.

`lib/domain` owns serializable typed aggregates and pure calculations. `lib/data` owns a versioned Drift database and transactional repository. `lib/services` owns portable data, image handling, device authentication and notification adapters. `lib/ui` owns screens and reusable controls. Main wires startup and error handling.

Persist profiles, library definitions, days, templates and memberships as versioned JSON aggregate payloads in separately indexed SQLite tables. This is a deliberate initial implementation tradeoff: sets/segments/groups are typed nested domain objects, atomically saved with their day, rather than one SQL row per segment. Profile foreign keys and unique profile/date enforce ownership. No database code generation is required for Drift custom SQL. The domain validator is required at both UI and import boundaries. Future normalized schema migration must preserve UUIDs and snapshots.

Writes are serialized and transactional. UI reports errors and does not announce successful saves before commit. State updates notify Riverpod consumers only after persistence. Draft edits persist per committed field/step operation. Database schemaVersion starts at 1; unsupported future schema fails visibly. Backups are versioned independently. The checked-in lockfile pins dependency resolution.

Security: Android private app directory, Android automatic backup disabled, optional OS credentials/biometric gate on start/resume, sensitive screen flag, secure storage for lock preference, no network SDKs. Export encryption is separate from at-rest SQLite protection. Files shared externally are outside the app sandbox. No claim of multi-user access isolation.

Quality: pure tests for conversions, snapshots, set/group validation, monthly anchors and imports; real in-memory Drift round trips and transaction rollback; widget and emulator smoke tests when available; format, analyze and release build. Signing identity and device verification are reported explicitly.
