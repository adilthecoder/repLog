import 'package:flutter_test/flutter_test.dart';
import 'package:replog/domain/models.dart';
import 'package:replog/data/store.dart';

void main() {
  test('barbell, dumbbell and machine conventions', () {
    expect(
      totalLoad(toMg(20, 'kg'), 'Barbell', toMg(20, 'kg')),
      toMg(60, 'kg'),
    );
    expect(totalLoad(toMg(25, 'kg'), 'Dumbbells (pair)', 0), toMg(50, 'kg'));
    expect(totalLoad(toMg(30, 'kg'), 'Cable', 0), toMg(30, 'kg'));
    expect(totalLoad(toMg(20, 'kg'), 'Plate machine', 0), toMg(40, 'kg'));
  });
  test('unit round trip and fractional precision', () {
    for (final value in [0, 1.25, 22.5, 100.001]) {
      expect(fromMg(toMg(value, 'lb'), 'lb'), closeTo(value, .000002));
    }
    expect(number(0), '0');
    expect(number(20), '20');
    expect(number(2.50), '2.5');
  });
  test(
    'historical snapshot is independent of profile and definition edits',
    () {
      final p = Profile(name: 'A');
      final d = Definition(name: 'Press', equipment: 'Barbell');
      final e = ExerciseLog.create(d, p, null);
      p.bar = 10000000;
      d.equipment = 'Machine';
      d.name = 'Renamed';
      expect(e.bar, 20000000);
      expect(e.name, 'Press');
      expect(e.equipment, 'Barbell');
    },
  );
  test('drop stages count once and suggested sets do not add volume', () {
    final e = ExerciseLog.create(
      Definition(name: 'Press', equipment: 'Dumbbells (pair)'),
      Profile(name: 'A'),
      null,
    );
    e.sets = [
      WorkingSet(
        complete: true,
        segments: [
          Segment(weight: 25000000, reps: 10),
          Segment(weight: 20000000, reps: 8),
          Segment(weight: 15000000, reps: 6),
        ],
      ),
      WorkingSet(segments: [Segment(weight: 50000000, reps: 20)]),
    ];
    expect(e.completedSets, 1);
    expect(e.volume, 1000000000);
  });
  test('completion filters targets, repeat does not copy confirmation', () {
    final p = Profile(name: 'A');
    final w = Workout(profileId: p.id, date: today());
    final e = ExerciseLog.create(
      Definition(
        name: 'Push-up',
        measurement: 'Reps only',
        equipment: 'Bodyweight',
      ),
      p,
      null,
    )..sets = [WorkingSet(complete: true), WorkingSet()];
    w.exercises = [e];
    w.finish();
    expect(w.completedSets, 1);
    expect(w.exercises.single.sets.length, 1);
    final repeated = w.repeat(today());
    expect(repeated.completedSets, 0);
    expect(repeated.id, isNot(w.id));
    expect(repeated.exercises.single.id, isNot(e.id));
    repeated.exercises.single.sets.single.segments.single.reps = 99;
    expect(e.sets.single.segments.single.reps, 10);
  });
  test('future completion and invalid measurements rejected', () {
    final w = Workout(profileId: 'p', date: '2099-01-01');
    expect(w.finish, throwsFormatException);
    expect(
      () => Segment(reps: 0).validate('Reps only', 'Bodyweight'),
      throwsFormatException,
    );
    expect(
      () => Segment(duration: 0).validate('Duration', 'Bodyweight'),
      throwsFormatException,
    );
    expect(
      () => Segment(distance: 0).validate('Distance', 'Bodyweight'),
      throwsFormatException,
    );
    expect(
      () => Segment(weight: 0).validate('Weight & reps', 'Barbell'),
      returnsNormally,
    );
  });
  test('billing anchor survives short months and payment undo', () {
    final m = Membership(
      profileId: 'p',
      gym: 'Gym',
      joined: '2024-01-01',
      due: '2024-01-31',
    );
    m.pay();
    expect(m.due, '2024-02-29');
    m.pay();
    expect(m.due, '2024-03-31');
    m.undo();
    expect(m.due, '2024-02-29');
    expect(m.payments.length, 1);
    expect(dateKey(nextDue(DateTime(2025, 1, 31), 1, 31, 30)), '2025-02-28');
  });
  test('invalid groups and duplicate membership rejected', () {
    final p = Profile(name: 'A');
    final w = Workout(profileId: p.id, date: today());
    final e = ExerciseLog.create(Definition(name: 'Press'), p, null);
    w.exercises = [e];
    w.groups = [
      {
        'id': 'g',
        'type': 'Superset',
        'members': [e.id],
      },
    ];
    expect(() => validateWorkout(w), throwsFormatException);
  });
}
