# RepLog — locked product scope

Source: Workout App Plan Evaluation (6b05d2dd-2e80-83e8-8d3d-2c9b6e728d03), read on 2026-11-25. The earlier generated MVP block was not recoverable; this specification reconstructs the explicit decisions from the conversation. It is a requirements document, not a completion claim. See RELEASE_STATUS.md for verified implementation coverage.

## Product
An offline, registration-free workout logbook for individuals, families and trainers. Configure once, plan quickly, train freely, record effortlessly. Android is the delivery target. No backend, analytics, coaching, nutrition, subscriptions, social feed, AI, cloud sync, estimated 1RM, AMRAP or EMOM.

## Required workflows
- Create independent profiles with name, kg/lb units, Beginner/Advanced/Expert mode, circuit override and default bar weight. No personal details required. Switch, edit and archive profiles without losing history.
- Shared predefined/custom exercise and category library; many-to-many categories, optional locally stored images and sensible icon fallback. Rename/archive definitions without rewriting history. Selecting overlapping categories deduplicates exercises.
- Measurements: weight/reps, reps, duration, distance, distance/duration, weight/duration, weight/distance, assisted weight/reps. Only relevant fields appear.
- Equipment: barbell per side, paired dumbbells, single dumbbell, machine/cable indicated load, plate machine per side, bodyweight, weighted bodyweight, assistance and bands. Profile, workout and exercise bar overrides, in increasing precedence. Historical snapshots preserve original equipment, units and bar values.
- Date-based quick log or optional plan; select categories/exercises, optional set targets; previous performance, duplicate set, step controls, one-tap completion, autosaved drafts. Only working sets. Unconfirmed suggested values never become performance.
- Straight sets, multi-segment drop sets, supersets, tri-sets, giant sets and circuits with rounds. Mode changes only hide creation controls; all history remains readable.
- Reusable templates from scratch or existing workouts; repeat workouts; copy structure and targets without copying completion state.
- Continuous daily timeline from profile creation: unrecorded, planned, in progress, completed, rest and skipped. Blank days are never automatically skipped. Edit/delete recorded workouts with explicit confirmation for destructive operations.
- Profile-specific pinned progress exercises, appropriate metrics, historical comparisons and personal bests; filters by date/category/exercise. No comparison between incompatible equipment/configurations.
- Optional separate gym membership, one active per profile, retained previous memberships, joining date, currency, fee, billing cycle, next due date, payments and undo. Payments advance from scheduled due date, preserving billing anchor.
- Opt-in local membership, planning and recording reminders. Suppress already completed/planned/rest days, cancel paid reminders, profile-specific preferences, generic lock-screen text and relevant navigation.
- Single-profile/date-range export and complete backup; preview import, validate versions/references/limits, explicit conflict choice, atomic import, no silent overwrite. Include images. Optional device authentication lock and encrypted portable backups. Local profiles are organizational separation, not separate authenticated accounts.

## Acceptance
Restart retains drafts; completing a workout excludes unchecked sets; changing default bar cannot alter old totals; 20 kg per side plus a 20 kg bar is 60 kg; paired 25 kg dumbbells are 50 kg total; a three-stage drop remains one working set; profile histories stay separate; backups round-trip all data; invalid imports leave storage unchanged; an actual Android release APK is built and inspected. Device checks must be distinguished from unit/widget tests.
