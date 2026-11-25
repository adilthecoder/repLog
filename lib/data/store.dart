import 'dart:convert';
import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import '../domain/models.dart';

class LogDatabase extends GeneratedDatabase {
  LogDatabase(super.executor);
  @override
  int get schemaVersion => 1;
  @override
  Iterable<TableInfo<Table, dynamic>> get allTables => [];
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [];
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await customStatement(
        'CREATE TABLE profiles (id TEXT PRIMARY KEY, payload TEXT NOT NULL CHECK(json_valid(payload)))',
      );
      await customStatement(
        "CREATE TABLE definitions (id TEXT PRIMARY KEY, kind TEXT NOT NULL CHECK(kind IN ('exercise','category')), payload TEXT NOT NULL CHECK(json_valid(payload)))",
      );
      await customStatement(
        'CREATE TABLE days (id TEXT PRIMARY KEY, profile_id TEXT NOT NULL REFERENCES profiles(id), day TEXT NOT NULL, payload TEXT NOT NULL CHECK(json_valid(payload)), UNIQUE(profile_id,day))',
      );
      for (final table in ['templates', 'memberships']) {
        await customStatement(
          'CREATE TABLE $table (id TEXT PRIMARY KEY, profile_id TEXT NOT NULL REFERENCES profiles(id), payload TEXT NOT NULL CHECK(json_valid(payload)))',
        );
        await customStatement(
          'CREATE INDEX ${table}_profile ON $table(profile_id)',
        );
      }
      await customStatement(
        'CREATE TABLE settings (id TEXT PRIMARY KEY, payload TEXT NOT NULL)',
      );
      await customStatement(
        'CREATE INDEX definition_kind ON definitions(kind)',
      );
    },
    onUpgrade: (m, from, to) async {
      throw StateError('Unsupported database migration $from to $to');
    },
    beforeOpen: (d) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
  static Future<LogDatabase> open() async {
    final dir = await getApplicationSupportDirectory();
    return LogDatabase(
      NativeDatabase.createInBackground(File('${dir.path}/replog.sqlite')),
    );
  }

  Future<List<Json>> rows(String table) async => (await customSelect(
    'SELECT payload FROM $table',
  ).get()).map((r) => jsonDecode(r.read<String>('payload')) as Json).toList();
  Future<void> put(String table, Json j) async {
    final columns = [
      'id',
      if (table == 'definitions') 'kind',
      if (['days', 'templates', 'memberships'].contains(table)) 'profile_id',
      if (table == 'days') 'day',
      'payload',
    ];
    final values = [
      j['id'],
      if (table == 'definitions') j['kind'],
      if (['days', 'templates', 'memberships'].contains(table)) j['profileId'],
      if (table == 'days') j['date'],
      jsonEncode(j),
    ];
    await customStatement(
      'INSERT INTO $table (${columns.join(',')}) VALUES (${columns.map((_) => '?').join(',')}) ON CONFLICT(id) DO UPDATE SET ${columns.skip(1).map((c) => '$c=excluded.$c').join(',')}',
      values,
    );
  }
}

class LogStore extends ChangeNotifier {
  final LogDatabase db;
  List<Profile> profiles = [];
  List<Definition> definitions = [];
  List<Workout> days = [];
  List<Template> templates = [];
  List<Membership> memberships = [];
  Future<void> _pending = Future.value();
  LogStore(this.db);
  Future<void> load() async {
    profiles = (await db.rows('profiles')).map(Profile.fromJson).toList();
    definitions = (await db.rows(
      'definitions',
    )).map(Definition.fromJson).toList();
    if (definitions.isEmpty) {
      await db.transaction(() async {
        for (final d in seedLibrary()) {
          await db.put('definitions', d.toJson());
        }
      });
      definitions = (await db.rows(
        'definitions',
      )).map(Definition.fromJson).toList();
    }
    days = (await db.rows('days')).map(Workout.fromJson).toList();
    templates = (await db.rows('templates')).map(Template.fromJson).toList();
    memberships = (await db.rows(
      'memberships',
    )).map(Membership.fromJson).toList();
    notifyListeners();
  }

  Future<void> _write(Future<void> Function() action) {
    final result = _pending.then((_) => action());
    _pending = result.catchError((Object _) {});
    return result;
  }

  Future<void> saveProfile(Profile p) => _write(() async {
    if (p.name.trim().isEmpty) {
      throw const FormatException('A profile name is required.');
    }
    await db.put('profiles', p.toJson());
    await load();
  });
  Future<void> saveDefinition(Definition d) => _write(() async {
    if (d.name.trim().isEmpty) {
      throw const FormatException('A name is required.');
    }
    if (definitions.any(
      (x) =>
          x.id != d.id &&
          !x.archived &&
          x.kind == d.kind &&
          x.name.toLowerCase() == d.name.toLowerCase(),
    )) {
      throw const FormatException('That name already exists.');
    }
    await db.put('definitions', d.toJson());
    await load();
  });
  Future<void> saveWorkout(Workout w) => _write(() async {
    validateWorkout(w);
    w.updated = DateTime.now().toUtc().toIso8601String();
    await db.put('days', w.toJson());
    await load();
  });
  Future<void> saveTemplate(Template t) => _write(() async {
    await db.put('templates', t.toJson());
    await load();
  });
  Future<void> saveMembership(Membership m) => _write(() async {
    await db.transaction(() async {
      if (!m.archived) {
        for (final old in memberships.where(
          (x) => x.profileId == m.profileId && x.id != m.id && !x.archived,
        )) {
          final copy = Membership.fromJson(old.toJson())..archived = true;
          await db.put('memberships', copy.toJson());
        }
      }
      await db.put('memberships', m.toJson());
    });
    await load();
  });
  Future<void> deleteDay(String id) => _write(() async {
    await db.customStatement('DELETE FROM days WHERE id=?', [id]);
    await load();
  });
  Future<void> deleteTemplate(String id) => _write(() async {
    await db.customStatement('DELETE FROM templates WHERE id=?', [id]);
    await load();
  });
  Workout? day(String profile, String date) =>
      days.where((w) => w.profileId == profile && w.date == date).firstOrNull;
  ExerciseLog? previous(String profile, String definition, String before) {
    final list =
        days
            .where(
              (d) =>
                  d.profileId == profile &&
                  d.date.compareTo(before) < 0 &&
                  d.status == 'completed',
            )
            .toList()
          ..sort((a, b) => b.date.compareTo(a.date));
    for (final w in list) {
      final e = w.exercises
          .where((e) => e.definitionId == definition)
          .firstOrNull;
      if (e != null) return e;
    }
    return null;
  }

  Future<Json> export({String? profileId, String? start, String? end}) async {
    await _pending;
    return db.transaction(() async {
      final p = profiles
          .where((p) => profileId == null || p.id == profileId)
          .toList();
      final ids = p.map((p) => p.id).toSet();
      return {
        'format': 'replog',
        'version': 1,
        'exportedAt': DateTime.now().toUtc().toIso8601String(),
        'profiles': p.map((p) => p.toJson()).toList(),
        'definitions': definitions.map((d) => d.toJson()).toList(),
        'days': days
            .where(
              (d) =>
                  ids.contains(d.profileId) &&
                  (start == null || d.date.compareTo(start) >= 0) &&
                  (end == null || d.date.compareTo(end) <= 0),
            )
            .map((d) => d.toJson())
            .toList(),
        'templates': templates
            .where((t) => ids.contains(t.profileId))
            .map((t) => t.toJson())
            .toList(),
        'memberships': memberships
            .where((m) => ids.contains(m.profileId))
            .map((m) => m.toJson())
            .toList(),
      };
    });
  }

  Future<void> importCopy(Json input) => _write(() async {
    validateBackup(input);
    final j = cloneJson(input);
    final profileMap = <String, String>{};
    final defMap = <String, String>{};
    for (final d in objects(j['definitions'])) {
      defMap[d['id']] = newId();
    }
    final defs = objects(j['definitions']);
    for (final d in defs) {
      d['id'] = defMap[d['id']];
      d['categories'] = (d['categories'] as List)
          .map((id) => defMap[id])
          .toList();
    }
    final ps = objects(j['profiles']);
    for (final p in ps) {
      final old = p['id'] as String;
      profileMap[old] = newId();
      p['id'] = profileMap[old];
      p['name'] = '${p['name']} (imported)';
      p['pins'] = (p['pins'] as List)
          .map((id) => defMap[id])
          .whereType<String>()
          .toList();
      p['reminders'] = Map<String, dynamic>.from(p['reminders'])
        ..['plan'] = false
        ..['log'] = false
        ..['fee'] = false;
    }
    Workout remap(Workout w) {
      final n = w.repeat(w.date);
      n.status = w.status;
      n.note = w.note;
      n.profileId = profileMap[w.profileId]!;
      for (var i = 0; i < n.exercises.length; i++) {
        final e = n.exercises[i];
        e.definitionId = defMap[e.definitionId]!;
        e.categories = e.categories.map((id) => defMap[id]!).toList();
        for (var k = 0; k < e.sets.length; k++) {
          e.sets[k].complete = w.exercises[i].sets[k].complete;
        }
      }
      return n;
    }

    await db.transaction(() async {
      for (final p in ps) {
        await db.put('profiles', p);
      }
      for (final d in defs) {
        await db.put('definitions', d);
      }
      for (final d in objects(j['days'])) {
        await db.put('days', remap(Workout.fromJson(d)).toJson());
      }
      for (final t in objects(j['templates'])) {
        final v = Template.fromJson(t);
        v.id = newId();
        v.profileId = profileMap[v.profileId]!;
        v.workout = remap(v.workout);
        await db.put('templates', v.toJson());
      }
      for (final m in objects(j['memberships'])) {
        m['id'] = newId();
        m['profileId'] = profileMap[m['profileId']];
        for (final p in m['payments'] as List) {
          p['id'] = newId();
        }
        await db.put('memberships', m);
      }
    });
    await load();
  });
}

void validDate(String date) {
  final parsed = DateTime.tryParse(date);
  if (parsed == null ||
      dateKey(parsed) != date ||
      parsed.year < 1900 ||
      parsed.year > 2200) {
    throw const FormatException('Invalid calendar date.');
  }
}

void validateWorkout(Workout w) {
  validDate(w.date);
  if (![
    'planned',
    'in progress',
    'completed',
    'rest',
    'skipped',
  ].contains(w.status)) {
    throw const FormatException('Invalid workout status.');
  }
  if (w.exercises.length > 200 || w.note.length > 10000) {
    throw const FormatException('Workout is too large.');
  }
  final ids = <String>{};
  for (final e in w.exercises) {
    if (!ids.add(e.id) ||
        !measurements.contains(e.measurement) ||
        !equipmentTypes.contains(e.equipment) ||
        !['kg', 'lb'].contains(e.unit) ||
        e.bar < 0 ||
        e.bar > 1000000000 ||
        e.increment <= 0 ||
        e.sets.length > 200) {
      throw const FormatException('Invalid exercise snapshot.');
    }
    for (final s in e.sets) {
      if (!ids.add(s.id) ||
          s.round < 1 ||
          s.round > 200 ||
          s.segments.isEmpty ||
          s.segments.length > 30) {
        throw const FormatException('Invalid working set.');
      }
      for (final v in s.segments) {
        if (s.complete) {
          v.validate(e.measurement, e.equipment);
        } else if (v.weight < 0 ||
            v.weight > 10000000000 ||
            v.reps < 0 ||
            v.reps > 100000 ||
            v.duration < 0 ||
            v.duration > 604800000 ||
            v.distance < 0 ||
            v.distance > 1000000000) {
          throw const FormatException('Targets are outside allowed limits.');
        }
      }
    }
  }
  final grouped = <String>{};
  for (final g in w.groups) {
    final members = List<String>.from(g['members']);
    final count = members.length;
    final type = g['type'];
    if (!['Superset', 'Tri-set', 'Giant set', 'Circuit'].contains(type) ||
        members.toSet().length != count ||
        members.any(
          (id) => !w.exercises.any((e) => e.id == id) || !grouped.add(id),
        ) ||
        (type == 'Superset' && count != 2) ||
        (type == 'Tri-set' && count != 3) ||
        (type == 'Giant set' && count < 4) ||
        (type == 'Circuit' && count < 2)) {
      throw const FormatException('Invalid exercise group.');
    }
  }
  if (w.status == 'completed' && w.completedSets == 0) {
    throw const FormatException('Completed workout has no performance.');
  }
  if (['rest', 'skipped'].contains(w.status) && w.completedSets > 0) {
    throw const FormatException(
      'A rest or skipped day cannot contain recorded sets.',
    );
  }
}

void validateBackup(Json j) {
  try {
    if (j['format'] != 'replog' || j['version'] != 1) {
      throw const FormatException('Unsupported RepLog backup version.');
    }
    for (final k in [
      'profiles',
      'definitions',
      'days',
      'templates',
      'memberships',
    ]) {
      if (j[k] is! List || (j[k] as List).length > 30000) {
        throw const FormatException('Invalid or oversized backup.');
      }
    }
    final ps = objects(j['profiles']).map(Profile.fromJson).toList();
    final ds = objects(j['definitions']).map(Definition.fromJson).toList();
    final ws = objects(j['days']).map(Workout.fromJson).toList();
    final ts = objects(j['templates']).map(Template.fromJson).toList();
    final ms = objects(j['memberships']).map(Membership.fromJson).toList();
    final ids = <String>{};
    for (final item in [
      ...ps.map((x) => x.toJson()),
      ...ds.map((x) => x.toJson()),
      ...ws.map((x) => x.toJson()),
      ...ts.map((x) => x.toJson()),
      ...ms.map((x) => x.toJson()),
    ]) {
      final id = item['id'];
      if (id is! String || id.isEmpty || id.length > 150 || !ids.add(id)) {
        throw const FormatException('Duplicate or invalid identifiers.');
      }
    }
    final pids = ps.map((p) => p.id).toSet();
    final eids = ds.where((d) => d.kind == 'exercise').map((d) => d.id).toSet();
    final cids = ds.where((d) => d.kind == 'category').map((d) => d.id).toSet();
    for (final p in ps) {
      validDate(p.created);
      final r = p.reminders;
      if (r['hour'] is! int ||
          r['hour'] < 0 ||
          r['hour'] > 23 ||
          r['minute'] is! int ||
          r['minute'] < 0 ||
          r['minute'] > 59 ||
          r['days'] is! List ||
          (r['days'] as List).length > 7 ||
          (r['days'] as List).any((d) => d is! int || d < 1 || d > 7) ||
          ![1, 2, 3, 5, 7, 14].contains(r['before']) ||
          ['plan', 'log', 'fee'].any((key) => r[key] is! bool)) {
        throw const FormatException('Invalid reminder preferences.');
      }
      if (p.name.trim().isEmpty ||
          p.name.length > 200 ||
          !['kg', 'lb'].contains(p.unit) ||
          !['Beginner', 'Advanced', 'Expert'].contains(p.mode) ||
          p.bar < 0 ||
          p.bar > 1000000000 ||
          p.pins.any((id) => !eids.contains(id))) {
        throw const FormatException('Invalid profile.');
      }
    }
    for (final d in ds) {
      if (d.name.trim().isEmpty ||
          d.name.length > 200 ||
          !['exercise', 'category'].contains(d.kind) ||
          !measurements.contains(d.measurement) ||
          !equipmentTypes.contains(d.equipment) ||
          d.increment <= 0 ||
          d.increment > 100000000 ||
          d.categories.any((id) => !cids.contains(id))) {
        throw const FormatException('Invalid library definition.');
      }
      if (d.image != null) {
        if (d.image!.length > 1400000 ||
            base64Decode(d.image!).length > 1000000) {
          throw const FormatException('Image too large.');
        }
      }
    }
    final dates = <String>{};
    for (final w in ws) {
      if (!pids.contains(w.profileId) ||
          !dates.add('${w.profileId}/${w.date}')) {
        throw const FormatException('Duplicate day or missing profile.');
      }
      validateWorkout(w);
      for (final e in w.exercises) {
        if (!eids.contains(e.definitionId) ||
            e.categories.any((id) => !cids.contains(id))) {
          throw const FormatException(
            'Missing exercise or category reference.',
          );
        }
      }
    }
    for (final t in ts) {
      if (!pids.contains(t.profileId) ||
          t.workout.profileId != t.profileId ||
          t.name.trim().isEmpty) {
        throw const FormatException('Invalid template owner.');
      }
      validateWorkout(t.workout);
      for (final e in t.workout.exercises) {
        if (!eids.contains(e.definitionId) ||
            e.categories.any((id) => !cids.contains(id))) {
          throw const FormatException('Invalid template references.');
        }
      }
    }
    final active = <String>{};
    for (final m in ms) {
      validDate(m.due);
      validDate(m.joined);
      if (!pids.contains(m.profileId) ||
          m.gym.isEmpty ||
          m.fee < 0 ||
          m.fee > 10000000000 ||
          ![0, 1, 3, 6, 12].contains(m.months) ||
          m.customDays < 1 ||
          m.customDays > 3650 ||
          m.anchor < 1 ||
          m.anchor > 31 ||
          !RegExp(r'^[A-Z]{3}$').hasMatch(m.currency) ||
          (!m.archived && !active.add(m.profileId))) {
        throw const FormatException('Invalid membership.');
      }
      for (final p in m.payments) {
        validDate(p['date']);
        validDate(p['due']);
        if (p['fee'] is! int || p['fee'] < 0 || p['currency'] is! String) {
          throw const FormatException('Invalid payment.');
        }
      }
    }
  } on FormatException {
    rethrow;
  } catch (_) {
    throw const FormatException('Malformed backup. No changes were made.');
  }
}
