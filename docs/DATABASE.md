# Database v1

Drift manages SQLite schema lifecycle and transactions. `PRAGMA foreign_keys=ON`.

| Table | Columns / constraints |
|---|---|
| profiles | id TEXT primary key, payload TEXT valid JSON |
| definitions | id TEXT primary key, kind TEXT (exercise/category), payload TEXT valid JSON |
| days | id TEXT primary key, profile_id REFERENCES profiles, day TEXT, payload TEXT, UNIQUE(profile_id,day) |
| templates | id TEXT primary key, profile_id REFERENCES profiles, payload TEXT |
| memberships | id TEXT primary key, profile_id REFERENCES profiles, payload TEXT |
| settings | id TEXT primary key, payload TEXT |

Profiles include name, unit, mode, creation date, archive flag, default bar, pinned IDs and reminder preferences. Exercises include categories, measurement, equipment, increment, image bytes and archive flag. Categories include name/image/archive.

Day aggregate: UUID, profile, local date, status, note, optional workout bar override, exercises and groups. Exercise instance snapshots definition ID/name/measurement/equipment/unit/bar/increment and contains working sets. Working set: UUID, round, complete flag, note, one or more segments. Segment: weight mg, reps, duration ms, distance mm, band label. Groups reference session exercise IDs. Templates store copied day structure with no performance flags. Memberships store fee/currency/cycle/due/anchor and payment history.

Indexes: day profile/date uniqueness; templates profile; memberships profile; definitions kind. JSON payloads validated by repository/domain, including nested IDs and bounds. SQLite backups are not copied while live; export reads a consistent transactional logical snapshot. Import is a single transaction. App-level image and archive size limits prevent unbounded imports. Database migration tests should accompany every schema increment.
