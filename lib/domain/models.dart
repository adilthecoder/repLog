import 'dart:convert';
import 'dart:math';
import 'package:uuid/uuid.dart';

String newId() => const Uuid().v4();
String dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String today() => dateKey(DateTime.now());
typedef Json = Map<String, dynamic>;
Json cloneJson(Json j) => jsonDecode(jsonEncode(j)) as Json;
List<Json> objects(dynamic value) =>
    (value as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
const measurements = [
  'Weight & reps',
  'Reps only',
  'Duration',
  'Distance',
  'Distance & duration',
  'Weight & duration',
  'Weight & distance',
  'Assisted weight & reps',
];
const equipmentTypes = [
  'Barbell',
  'Dumbbells (pair)',
  'Single dumbbell',
  'Cable',
  'Machine',
  'Plate machine',
  'Bodyweight',
  'Weighted bodyweight',
  'Assisted',
  'Band',
];
bool usesWeight(String m) => m.contains('Weight') || m.contains('weight');
bool usesReps(String m) => m.toLowerCase().contains('reps');
bool usesTime(String m) => m.toLowerCase().contains('duration');
bool usesDistance(String m) => m.toLowerCase().contains('distance');
int toMg(num value, String unit) =>
    (value * (unit == 'lb' ? 453592.37 : 1000000)).round();
double fromMg(int value, String unit) =>
    value / (unit == 'lb' ? 453592.37 : 1000000);
String number(num n) =>
    n.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
int totalLoad(int entry, String equipment, int bar) => switch (equipment) {
  'Barbell' => entry * 2 + bar,
  'Dumbbells (pair)' || 'Plate machine' => entry * 2,
  _ => entry,
};
String loadLabel(String equipment) => switch (equipment) {
  'Barbell' || 'Plate machine' => 'Per side',
  'Dumbbells (pair)' => 'Per dumbbell',
  'Assisted' => 'Assistance',
  _ => 'Load',
};

class Profile {
  String id, name, unit, mode, created;
  int bar;
  bool archived, circuits, trainer;
  List<String> pins;
  Json reminders;
  Profile({
    String? id,
    required this.name,
    this.unit = 'kg',
    this.mode = 'Beginner',
    String? created,
    this.bar = 20000000,
    this.archived = false,
    this.circuits = false,
    this.trainer = false,
    List<String>? pins,
    Json? reminders,
  }) : id = id ?? newId(),
       created = created ?? today(),
       pins = pins ?? [],
       reminders =
           reminders ??
           {
             'plan': false,
             'log': false,
             'fee': false,
             'hour': 20,
             'minute': 0,
             'days': [1, 2, 3, 4, 5, 6, 7],
             'before': 3,
           };
  Json toJson() => {
    'id': id,
    'name': name,
    'unit': unit,
    'mode': mode,
    'created': created,
    'bar': bar,
    'archived': archived,
    'circuits': circuits,
    'trainer': trainer,
    'pins': pins,
    'reminders': reminders,
  };
  factory Profile.fromJson(Json j) => Profile(
    id: j['id'],
    name: j['name'],
    unit: j['unit'],
    mode: j['mode'],
    created: j['created'],
    bar: j['bar'],
    archived: j['archived'],
    circuits: j['circuits'],
    trainer: j['trainer'],
    pins: List<String>.from(j['pins']),
    reminders: Map<String, dynamic>.from(j['reminders']),
  );
}

class Definition {
  String id, name, kind, measurement, equipment;
  List<String> categories;
  String? image;
  bool archived;
  int increment;
  Definition({
    String? id,
    required this.name,
    this.kind = 'exercise',
    this.measurement = 'Weight & reps',
    this.equipment = 'Machine',
    List<String>? categories,
    this.image,
    this.archived = false,
    this.increment = 2500000,
  }) : id = id ?? newId(),
       categories = categories ?? [];
  Json toJson() => {
    'id': id,
    'name': name,
    'kind': kind,
    'measurement': measurement,
    'equipment': equipment,
    'categories': categories,
    'image': image,
    'archived': archived,
    'increment': increment,
  };
  factory Definition.fromJson(Json j) => Definition(
    id: j['id'],
    name: j['name'],
    kind: j['kind'],
    measurement: j['measurement'],
    equipment: j['equipment'],
    categories: List<String>.from(j['categories']),
    image: j['image'],
    archived: j['archived'],
    increment: j['increment'],
  );
}

class Segment {
  int weight, reps, duration, distance;
  String band;
  Segment({
    this.weight = 0,
    this.reps = 10,
    this.duration = 30000,
    this.distance = 100000,
    this.band = '',
  });
  Json toJson() => {
    'weight': weight,
    'reps': reps,
    'duration': duration,
    'distance': distance,
    'band': band,
  };
  factory Segment.fromJson(Json j) => Segment(
    weight: j['weight'],
    reps: j['reps'],
    duration: j['duration'],
    distance: j['distance'],
    band: j['band'],
  );
  Segment copy() => Segment.fromJson(toJson());
  void validate(String measurement, String equipment) {
    if (weight < 0 ||
        weight > 10000000000 ||
        reps < 0 ||
        reps > 100000 ||
        duration < 0 ||
        duration > 604800000 ||
        distance < 0 ||
        distance > 1000000000) {
      throw const FormatException('Measurements are outside allowed limits.');
    }
    if (usesReps(measurement) && reps == 0) {
      throw const FormatException('Enter at least one repetition.');
    }
    if (usesTime(measurement) && duration == 0) {
      throw const FormatException('Duration must be positive.');
    }
    if (usesDistance(measurement) && distance == 0) {
      throw const FormatException('Distance must be positive.');
    }
    if (equipment == 'Band' && band.trim().isEmpty) {
      throw const FormatException('Enter a band resistance label.');
    }
  }
}

class WorkingSet {
  String id, note;
  int round;
  bool complete;
  List<Segment> segments;
  WorkingSet({
    String? id,
    this.note = '',
    this.round = 1,
    this.complete = false,
    List<Segment>? segments,
  }) : id = id ?? newId(),
       segments = segments ?? [Segment()];
  Json toJson() => {
    'id': id,
    'note': note,
    'round': round,
    'complete': complete,
    'segments': segments.map((s) => s.toJson()).toList(),
  };
  factory WorkingSet.fromJson(Json j) => WorkingSet(
    id: j['id'],
    note: j['note'],
    round: j['round'],
    complete: j['complete'],
    segments: objects(j['segments']).map(Segment.fromJson).toList(),
  );
  WorkingSet copy({bool reset = false}) {
    final s = WorkingSet.fromJson(toJson());
    s.id = newId();
    if (reset) s.complete = false;
    return s;
  }
}

class ExerciseLog {
  String id, definitionId, name, measurement, equipment, unit, note;
  int bar, increment;
  List<String> categories;
  List<WorkingSet> sets;
  ExerciseLog({
    String? id,
    required this.definitionId,
    required this.name,
    required this.measurement,
    required this.equipment,
    required this.unit,
    required this.bar,
    required this.increment,
    this.note = '',
    List<String>? categories,
    List<WorkingSet>? sets,
  }) : id = id ?? newId(),
       categories = categories ?? [],
       sets = sets ?? [];
  factory ExerciseLog.create(Definition d, Profile p, int? workoutBar) =>
      ExerciseLog(
        definitionId: d.id,
        name: d.name,
        measurement: d.measurement,
        equipment: d.equipment,
        unit: p.unit,
        bar: workoutBar ?? p.bar,
        increment: d.increment,
        categories: List.of(d.categories),
      );
  Json toJson() => {
    'id': id,
    'definitionId': definitionId,
    'name': name,
    'measurement': measurement,
    'equipment': equipment,
    'unit': unit,
    'bar': bar,
    'increment': increment,
    'note': note,
    'categories': categories,
    'sets': sets.map((s) => s.toJson()).toList(),
  };
  factory ExerciseLog.fromJson(Json j) => ExerciseLog(
    id: j['id'],
    definitionId: j['definitionId'],
    name: j['name'],
    measurement: j['measurement'],
    equipment: j['equipment'],
    unit: j['unit'],
    bar: j['bar'],
    increment: j['increment'],
    note: j['note'],
    categories: List<String>.from(j['categories']),
    sets: objects(j['sets']).map(WorkingSet.fromJson).toList(),
  );
  String get signature =>
      '$definitionId|$measurement|$equipment|${equipment == 'Barbell' ? bar : 0}';
  int get volume =>
      equipment == 'Assisted' ||
          equipment == 'Band' ||
          !usesWeight(measurement) ||
          !usesReps(measurement)
      ? 0
      : sets
            .where((s) => s.complete)
            .fold(
              0,
              (a, s) =>
                  a +
                  s.segments.fold(
                    0,
                    (a, v) => a + totalLoad(v.weight, equipment, bar) * v.reps,
                  ),
            );
  int get completedSets => sets.where((s) => s.complete).length;
  List<Segment> get actual =>
      sets.where((s) => s.complete).expand((s) => s.segments).toList();
}

class Workout {
  String id, profileId, date, status, note, updated;
  int? bar;
  List<ExerciseLog> exercises;
  List<Json> groups;
  Workout({
    String? id,
    required this.profileId,
    required this.date,
    this.status = 'planned',
    this.note = '',
    this.bar,
    List<ExerciseLog>? exercises,
    List<Json>? groups,
    String? updated,
  }) : id = id ?? newId(),
       exercises = exercises ?? [],
       groups = groups ?? [],
       updated = updated ?? DateTime.now().toUtc().toIso8601String();
  Json toJson() => {
    'id': id,
    'profileId': profileId,
    'date': date,
    'status': status,
    'note': note,
    'bar': bar,
    'updated': updated,
    'exercises': exercises.map((e) => e.toJson()).toList(),
    'groups': groups,
  };
  factory Workout.fromJson(Json j) => Workout(
    id: j['id'],
    profileId: j['profileId'],
    date: j['date'],
    status: j['status'],
    note: j['note'],
    bar: j['bar'],
    updated: j['updated'],
    exercises: objects(j['exercises']).map(ExerciseLog.fromJson).toList(),
    groups: objects(j['groups']),
  );
  Workout copy() => Workout.fromJson(cloneJson(toJson()));
  int get completedSets => exercises.fold(0, (n, e) => n + e.completedSets);
  int get volume => exercises.fold(0, (n, e) => n + e.volume);
  void finish() {
    if (date.compareTo(today()) > 0) {
      throw const FormatException(
        'Future workouts can be planned, not completed.',
      );
    }
    if (completedSets == 0) {
      throw const FormatException('Confirm at least one working set first.');
    }
    for (final e in exercises) {
      for (final s in e.sets.where((s) => s.complete)) {
        for (final v in s.segments) {
          v.validate(e.measurement, e.equipment);
        }
      }
      e.sets.removeWhere((s) => !s.complete);
    }
    exercises.removeWhere((e) => e.sets.isEmpty);
    final ids = exercises.map((e) => e.id).toSet();
    groups.removeWhere((g) => !(g['members'] as List).every(ids.contains));
    status = 'completed';
  }

  Workout repeat(String day) {
    final w = copy();
    w.id = newId();
    w.date = day;
    w.status = 'planned';
    w.updated = DateTime.now().toUtc().toIso8601String();
    final ids = <String, String>{};
    for (final e in w.exercises) {
      ids[e.id] = newId();
      e.id = ids[e.id]!;
      e.sets = e.sets.map((s) => s.copy(reset: true)).toList();
    }
    for (final g in w.groups) {
      g['id'] = newId();
      g['members'] = (g['members'] as List).map((id) => ids[id]).toList();
    }
    return w;
  }
}

class Template {
  String id, name, profileId;
  Workout workout;
  Template({
    String? id,
    required this.name,
    required this.profileId,
    required this.workout,
  }) : id = id ?? newId();
  Json toJson() => {
    'id': id,
    'name': name,
    'profileId': profileId,
    'workout': workout.toJson(),
  };
  factory Template.fromJson(Json j) => Template(
    id: j['id'],
    name: j['name'],
    profileId: j['profileId'],
    workout: Workout.fromJson(j['workout']),
  );
}

DateTime nextDue(DateTime due, int months, int anchor, int customDays) {
  if (months == 0) return due.add(Duration(days: customDays));
  final m = DateTime(due.year, due.month + months, 1);
  return DateTime(
    m.year,
    m.month,
    min(anchor, DateTime(m.year, m.month + 1, 0).day),
  );
}

class Membership {
  String id, profileId, gym, joined, due, currency;
  int fee, months, customDays, anchor;
  bool archived;
  List<Json> payments;
  Membership({
    String? id,
    required this.profileId,
    required this.gym,
    required this.joined,
    required this.due,
    this.currency = 'PKR',
    this.fee = 0,
    this.months = 1,
    this.customDays = 30,
    int? anchor,
    this.archived = false,
    List<Json>? payments,
  }) : id = id ?? newId(),
       anchor = anchor ?? DateTime.parse(due).day,
       payments = payments ?? [];
  Json toJson() => {
    'id': id,
    'profileId': profileId,
    'gym': gym,
    'joined': joined,
    'due': due,
    'currency': currency,
    'fee': fee,
    'months': months,
    'customDays': customDays,
    'anchor': anchor,
    'archived': archived,
    'payments': payments,
  };
  factory Membership.fromJson(Json j) => Membership(
    id: j['id'],
    profileId: j['profileId'],
    gym: j['gym'],
    joined: j['joined'],
    due: j['due'],
    currency: j['currency'],
    fee: j['fee'],
    months: j['months'],
    customDays: j['customDays'],
    anchor: j['anchor'],
    archived: j['archived'],
    payments: objects(j['payments']),
  );
  void pay() {
    payments.add({
      'id': newId(),
      'date': today(),
      'due': due,
      'fee': fee,
      'currency': currency,
    });
    due = dateKey(nextDue(DateTime.parse(due), months, anchor, customDays));
  }

  void undo() {
    if (payments.isNotEmpty) {
      due = payments.last['due'];
      payments.removeLast();
    }
  }
}

List<Definition> seedLibrary() {
  final cats = [
    'Chest',
    'Back',
    'Shoulders',
    'Biceps',
    'Triceps',
    'Legs',
    'Core',
    'Cardio',
    'Forearms',
    'Traps',
    'Push',
    'Pull',
    'Full Body',
    'Functional',
  ];
  final result = cats
      .map(
        (c) => Definition(
          id: 'category-${c.toLowerCase().replaceAll(' ', '-')}',
          name: c,
          kind: 'category',
        ),
      )
      .toList();
  void add(String name, String cat, String equipment, String measurement) {
    final names = [
      cat,
      'Full Body',
      if (['Chest', 'Shoulders', 'Triceps'].contains(cat)) 'Push',
      if (['Back', 'Biceps', 'Traps'].contains(cat)) 'Pull',
    ];
    result.add(
      Definition(
        id: 'exercise-${name.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '-')}',
        name: name,
        equipment: equipment,
        measurement: measurement,
        categories: names
            .map(
              (n) => result
                  .firstWhere((d) => d.kind == 'category' && d.name == n)
                  .id,
            )
            .toList(),
      ),
    );
  }

  for (final row in <List<String>>[
    ['Bench Press', 'Chest', 'Barbell'],
    ['Incline Bench Press', 'Chest', 'Barbell'],
    ['Incline Dumbbell Press', 'Chest', 'Dumbbells (pair)'],
    ['Pec Deck', 'Chest', 'Machine'],
    ['Cable Fly', 'Chest', 'Cable'],
    ['Deadlift', 'Back', 'Barbell'],
    ['Barbell Row', 'Back', 'Barbell'],
    ['Lat Pulldown', 'Back', 'Cable'],
    ['Seated Row', 'Back', 'Cable'],
    ['Shoulder Press', 'Shoulders', 'Dumbbells (pair)'],
    ['Lateral Raise', 'Shoulders', 'Dumbbells (pair)'],
    ['Reverse Fly', 'Shoulders', 'Machine'],
    ['Barbell Curl', 'Biceps', 'Barbell'],
    ['Hammer Curl', 'Biceps', 'Dumbbells (pair)'],
    ['Preacher Curl', 'Biceps', 'Single dumbbell'],
    ['Triceps Pushdown', 'Triceps', 'Cable'],
    ['Skull Crushers', 'Triceps', 'Barbell'],
    ['Overhead Extension', 'Triceps', 'Single dumbbell'],
    ['Squat', 'Legs', 'Barbell'],
    ['Leg Press', 'Legs', 'Plate machine'],
    ['Leg Curl', 'Legs', 'Machine'],
    ['Leg Extension', 'Legs', 'Machine'],
    ['Wrist Curl', 'Forearms', 'Single dumbbell'],
    ['Shrugs', 'Traps', 'Dumbbells (pair)'],
  ]) {
    add(row[0], row[1], row[2], 'Weight & reps');
  }
  for (final row in [
    ['Push-ups', 'Chest'],
    ['Pull-ups', 'Back'],
    ['Bodyweight Squats', 'Legs'],
    ['Burpees', 'Functional'],
    ['Crunches', 'Core'],
    ['Leg Raises', 'Core'],
    ['Jumping Jacks', 'Functional'],
  ]) {
    add(row[0], row[1], 'Bodyweight', 'Reps only');
  }
  add('Plank', 'Core', 'Bodyweight', 'Duration');
  add('Running', 'Cardio', 'Bodyweight', 'Distance & duration');
  add('Cycling', 'Cardio', 'Bodyweight', 'Distance & duration');
  add('Walking', 'Cardio', 'Bodyweight', 'Distance');
  add('Farmer Carry', 'Traps', 'Dumbbells (pair)', 'Weight & distance');
  add('Weighted Plank', 'Core', 'Weighted bodyweight', 'Weight & duration');
  add('Assisted Pull-ups', 'Back', 'Assisted', 'Assisted weight & reps');
  return result;
}
