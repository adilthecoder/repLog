import 'dart:convert';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:replog/domain/models.dart';
import 'package:replog/data/store.dart';
import 'package:replog/services/portability.dart';

void main() {
  late LogDatabase db;
  late LogStore store;
  setUp(() async {
    db = LogDatabase(NativeDatabase.memory());
    store = LogStore(db);
    await store.load();
  });
  tearDown(() async {
    await db.close();
  });
  test(
    'grouped drop sets, templates and payments survive copy import',
    () async {
      final p = Profile(name: 'Expert', mode: 'Expert');
      await store.saveProfile(p);
      final defs = store.definitions
          .where((d) => d.kind == 'exercise')
          .take(2)
          .toList();
      final a = ExerciseLog.create(defs[0], p, null)
        ..sets = [
          WorkingSet(
            complete: true,
            round: 1,
            segments: [
              Segment(weight: 20000000, reps: 10),
              Segment(weight: 15000000, reps: 8),
            ],
          ),
        ];
      final b = ExerciseLog.create(defs[1], p, null)
        ..sets = [WorkingSet(complete: true, round: 1)];
      final w = Workout(
        profileId: p.id,
        date: today(),
        exercises: [a, b],
        groups: [
          {
            'id': newId(),
            'type': 'Superset',
            'members': [a.id, b.id],
          },
        ],
      )..finish();
      await store.saveWorkout(w);
      await store.saveTemplate(
        Template(name: 'Push', profileId: p.id, workout: w.repeat(today())),
      );
      final m = Membership(
        profileId: p.id,
        gym: 'Iron',
        joined: today(),
        due: '2027-01-31',
      )..pay();
      await store.saveMembership(m);
      final data = await store.export();
      await store.importCopy(data);
      final imported = store.days.firstWhere((d) => d.profileId != p.id);
      expect(
        imported.groups.single['members'],
        imported.exercises.map((e) => e.id).toList(),
      );
      expect(imported.completedSets, 2);
      expect(imported.exercises.first.sets.single.segments.length, 2);
      expect(
        store.templates
            .firstWhere((t) => t.profileId != p.id)
            .workout
            .completedSets,
        0,
      );
      expect(
        store.memberships.firstWhere((m) => m.profileId != p.id).due,
        '2027-02-28',
      );
    },
  );
  test('invalid reminder ranges rejected before import', () async {
    await store.saveProfile(Profile(name: 'A'));
    final data = await store.export();
    (data['profiles'][0]['reminders'] as Map)['hour'] = 99;
    await expectLater(store.importCopy(data), throwsFormatException);
    expect(store.profiles.length, 1);
  });
  test(
    'draft survives reload, profiles isolated, conflicting dates fail',
    () async {
      final p = Profile(name: 'A'), q = Profile(name: 'B');
      await store.saveProfile(p);
      await store.saveProfile(q);
      final w = Workout(
        profileId: p.id,
        date: today(),
        note: 'Autosaved draft',
      );
      await store.saveWorkout(w);
      final next = LogStore(db);
      await next.load();
      expect(next.day(p.id, today())?.note, 'Autosaved draft');
      expect(next.day(q.id, today()), isNull);
      await expectLater(
        store.saveWorkout(Workout(profileId: p.id, date: today())),
        throwsA(anything),
      );
      expect(store.day(p.id, today())?.id, w.id);
    },
  );
  test(
    'encrypted full backup round trip and import preserves source',
    () async {
      final p = Profile(name: 'Trainer');
      await store.saveProfile(p);
      final e =
          ExerciseLog.create(
              store.definitions.firstWhere((d) => d.kind == 'exercise'),
              p,
              null,
            )
            ..sets = [
              WorkingSet(
                complete: true,
                segments: [Segment(weight: 20000000, reps: 12)],
              ),
            ];
      final w = Workout(profileId: p.id, date: today(), exercises: [e])
        ..finish();
      await store.saveWorkout(w);
      final data = await store.export();
      final bytes = await Portability.encode(data, 'correct horse battery');
      expect(utf8.decode(bytes), isNot(contains('Trainer')));
      await expectLater(
        Portability.decode(bytes, 'wrong'),
        throwsFormatException,
      );
      final decoded = await Portability.decode(bytes, 'correct horse battery');
      await store.importCopy(decoded);
      expect(store.profiles.length, 2);
      expect(store.days.length, 2);
      final imported = store.days.firstWhere((d) => d.id != w.id);
      expect(imported.volume, w.volume);
      expect(imported.completedSets, 1);
      expect(imported.exercises.single.definitionId, isNot(e.definitionId));
      expect(store.day(p.id, today())!.exercises.single.bar, 20000000);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
  test('malformed import leaves all rows unchanged', () async {
    final p = Profile(name: 'A');
    await store.saveProfile(p);
    final data = await store.export();
    data['days'] = [Workout(profileId: 'missing', date: today()).toJson()];
    await expectLater(store.importCopy(data), throwsFormatException);
    expect(store.profiles.length, 1);
    expect((await db.rows('profiles')).length, 1);
    expect((await db.rows('days')), isEmpty);
  });
  test('SQLite foreign keys and transaction rollback', () async {
    await expectLater(
      db.transaction(() async {
        await db.put('profiles', Profile(id: 'p', name: 'A').toJson());
        await db.put(
          'days',
          Workout(profileId: 'missing', date: today()).toJson(),
        );
      }),
      throwsA(anything),
    );
    expect(await db.rows('profiles'), isEmpty);
  });
  test(
    'membership archives prior active membership without removing payments',
    () async {
      final p = Profile(name: 'A');
      await store.saveProfile(p);
      final old = Membership(
        profileId: p.id,
        gym: 'Old',
        joined: today(),
        due: today(),
      )..pay();
      await store.saveMembership(old);
      await store.saveMembership(
        Membership(profileId: p.id, gym: 'New', joined: today(), due: today()),
      );
      expect(store.memberships.where((m) => !m.archived).length, 1);
      expect(
        store.memberships.firstWhere((m) => m.id == old.id).payments.length,
        1,
      );
    },
  );
}
