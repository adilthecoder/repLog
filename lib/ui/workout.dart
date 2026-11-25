import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../main.dart';
import '../data/store.dart';
import '../domain/models.dart';
import 'common.dart';
import 'forms.dart';

class WorkoutScreen extends ConsumerStatefulWidget {
  final String profileId, date;
  const WorkoutScreen({super.key, required this.profileId, required this.date});
  @override
  ConsumerState<WorkoutScreen> createState() => _WorkoutState();
}

class _WorkoutState extends ConsumerState<WorkoutScreen> {
  late Workout w;
  late Profile p;
  late LogStore store;
  bool saving = false;
  String? saveError;
  int writes = 0;
  bool get readOnly => w.status == 'completed';
  @override
  void initState() {
    super.initState();
    store = ref.read(storeProvider);
    p = store.profiles.firstWhere((p) => p.id == widget.profileId);
    w =
        store.day(p.id, widget.date)?.copy() ??
        Workout(profileId: p.id, date: widget.date);
  }

  Future<void> save() async {
    final sequence = ++writes;
    setState(() {
      saving = true;
      saveError = null;
    });
    try {
      await store.saveWorkout(w.copy());
      if (mounted && sequence == writes) setState(() => saving = false);
    } catch (e) {
      if (mounted && sequence == writes) {
        setState(() {
          saving = false;
          saveError = e is FormatException ? e.message : e.toString();
        });
      }
      rethrow;
    }
  }

  void change(VoidCallback action) {
    setState(action);
    guard(context, save);
  }

  Future<void> leave() async {
    if (saveError != null) {
      message(context, 'Save failed. Retry before leaving.');
      return;
    }
    if (saving) {
      message(context, 'Saving your latest changes…');
      return;
    }
    context.go('/profile/${p.id}');
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving && saveError == null,
    child: Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back to profile',
          onPressed: leave,
          icon: const Icon(Icons.arrow_back),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(w.date),
            Text(
              saveError != null
                  ? 'Not saved — retry'
                  : saving
                  ? 'Saving…'
                  : store.day(p.id, w.date) == null
                  ? 'New workout'
                  : 'Saved on this device',
              style: TextStyle(
                fontSize: 11,
                color: saveError != null
                    ? Colors.orange
                    : const Color(0xFFB9F36B),
              ),
            ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Workout options',
            onSelected: menu,
            itemBuilder: (c) => [
              const PopupMenuItem(
                value: 'template',
                child: Text('Save as template'),
              ),
              if (!readOnly)
                const PopupMenuItem(
                  value: 'bar',
                  child: Text('Workout bar override'),
                ),
              const PopupMenuItem(value: 'note', child: Text('Workout note')),
              if (!readOnly)
                const PopupMenuItem(
                  value: 'rest',
                  child: Text('Mark rest day'),
                ),
              if (!readOnly)
                const PopupMenuItem(
                  value: 'skipped',
                  child: Text('Mark skipped'),
                ),
              if (readOnly)
                const PopupMenuItem(
                  value: 'reopen',
                  child: Text('Edit completed workout'),
                ),
              const PopupMenuItem(
                value: 'delete',
                child: Text('Delete this day'),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (saveError != null)
              MaterialBanner(
                content: Text(saveError!),
                actions: [
                  TextButton(
                    onPressed: () => guard(context, save),
                    child: const Text('Retry save'),
                  ),
                ],
              ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          readOnly ? 'Session complete' : 'Your working sets',
                          style: const TextStyle(
                            fontSize: 25,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      statusChip(w.status),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${w.completedSets} confirmed sets · ${number(fromMg(w.volume, p.unit))} ${p.unit}·reps',
                    style: const TextStyle(color: Color(0xFFB9F36B)),
                  ),
                  if (w.note.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(w.note),
                    ),
                  if (!readOnly) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: addExercises,
                          icon: const Icon(Icons.add),
                          label: const Text('Add exercises'),
                        ),
                        if (p.mode != 'Beginner' || p.circuits)
                          OutlinedButton.icon(
                            onPressed: groupExercises,
                            icon: const Icon(Icons.link),
                            label: const Text('Group exercises'),
                          ),
                      ],
                    ),
                  ],
                  for (final g in w.groups)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    g['type'],
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFFB9F36B),
                                    ),
                                  ),
                                ),
                                if (!readOnly)
                                  IconButton(
                                    tooltip: 'Ungroup',
                                    onPressed: () =>
                                        change(() => w.groups.remove(g)),
                                    icon: const Icon(Icons.link_off),
                                  ),
                              ],
                            ),
                            Text(
                              (g['members'] as List)
                                  .map(
                                    (id) => w.exercises
                                        .firstWhere((e) => e.id == id)
                                        .name,
                                  )
                                  .join(' → '),
                            ),
                            if (!readOnly)
                              TextButton.icon(
                                onPressed: () => addRound(g),
                                icon: const Icon(Icons.add),
                                label: const Text('Add next round'),
                              ),
                          ],
                        ),
                      ),
                    ),
                  if (w.exercises.isEmpty)
                    empty(
                      'Build your session',
                      'Choose categories or individual exercises. You can add a custom exercise here too.',
                    ),
                  for (final e in w.exercises) exerciseCard(e),
                  if (!readOnly && w.exercises.isNotEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        'Targets are not performance until you confirm each working set. Unchecked sets are excluded when you finish.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFFA7B2AA),
                        ),
                      ),
                    ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
            if (!readOnly)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => guard(context, () async {
                          w.status = 'planned';
                          await save();
                          await ref.read(remindersProvider).refresh(store);
                          if (context.mounted) {
                            message(
                              context,
                              'Plan saved. Return here to record your working sets.',
                            );
                          }
                        }),
                        child: const Text('Save plan'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: saving
                            ? null
                            : () => guard(context, () async {
                                final completed = w.copy()..finish();
                                setState(() => w = completed);
                                await save();
                                await ref
                                    .read(remindersProvider)
                                    .refresh(store);
                                if (context.mounted) {
                                  message(context, 'Workout completed.');
                                }
                              }),
                        icon: const Icon(Icons.check),
                        label: const Text('Finish workout'),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );
  Future<void> menu(String value) => guard(context, () async {
    switch (value) {
      case 'rest':
      case 'skipped':
        if (w.completedSets > 0) {
          throw const FormatException(
            'This day has recorded sets. Remove or unconfirm them before changing its status.',
          );
        }
        if (value == 'skipped' && w.date.compareTo(today()) > 0) {
          throw const FormatException(
            'Future days can be planned or marked as rest.',
          );
        }
        if (w.exercises.isNotEmpty &&
            !await confirm(
              context,
              'Mark $value?',
              'Remove this day’s unperformed plan?',
            )) {
          return;
        }
        w.exercises = [];
        w.groups = [];
        w.status = value;
        await save();
        await ref.read(remindersProvider).refresh(store);
      case 'template':
        if (w.exercises.isEmpty) {
          throw const FormatException('Add some exercises first.');
        }
        final name = await ask(context, 'Template name');
        if (name == null || name.trim().isEmpty) return;
        await store.saveTemplate(
          Template(
            name: name.trim(),
            profileId: p.id,
            workout: w.repeat(w.date),
          ),
        );
        if (mounted) {
          message(
            context,
            'Template saved with targets and no completed sets.',
          );
        }
      case 'note':
        final note = await ask(context, 'Workout note', initial: w.note);
        if (note != null) {
          w.note = note;
          await save();
        }
      case 'bar':
        final text = await ask(
          context,
          'Workout bar (${p.unit})',
          initial: number(fromMg(w.bar ?? p.bar, p.unit)),
          hint: 'Applies to exercises added next',
        );
        if (text == null) return;
        final value = num.tryParse(text);
        if (value == null || !value.isFinite || value < 0 || value > 1000) {
          throw const FormatException('Enter a valid bar weight.');
        }
        w.bar = toMg(value, p.unit);
        await save();
        if (mounted) {
          message(
            context,
            'Override applies to newly added exercises. Existing snapshots stay unchanged.',
          );
        }
      case 'reopen':
        if (await confirm(
          context,
          'Edit completed workout?',
          'Changes will update this day’s history and progress.',
        )) {
          w.status = 'in progress';
          await save();
        }
      case 'delete':
        if (await confirm(
          context,
          'Delete this day?',
          'The workout, sets and notes for ${w.date} will be removed. Export first if you need a copy.',
          action: 'Delete',
        )) {
          await store.deleteDay(w.id);
          await ref.read(remindersProvider).refresh(store);
          if (mounted) context.go('/profile/${p.id}');
        }
    }
  });
  Future<void> addExercises() async {
    final selected = <String>{};
    final cats = <String>{};
    String query = '';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(c).height * .88,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Choose your exercises',
                        style: TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search),
                          hintText: 'Search exercises',
                        ),
                        onChanged: (v) => set(() => query = v),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 52,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: store.definitions
                              .where((d) => d.kind == 'category' && !d.archived)
                              .map(
                                (cat) => Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: FilterChip(
                                    label: Text(cat.name),
                                    selected: cats.contains(cat.id),
                                    onSelected: (v) => set(() {
                                      v
                                          ? cats.add(cat.id)
                                          : cats.remove(cat.id);
                                    }),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                      TextButton(
                        onPressed: () => set(() {
                          selected.addAll(
                            store.definitions
                                .where(
                                  (d) =>
                                      d.kind == 'exercise' &&
                                      !d.archived &&
                                      (cats.isEmpty ||
                                          d.categories.any(cats.contains)) &&
                                      d.name.toLowerCase().contains(
                                        query.toLowerCase(),
                                      ),
                                )
                                .map((d) => d.id),
                          );
                        }),
                        child: const Text('Select all shown'),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    children: store.definitions
                        .where(
                          (d) =>
                              d.kind == 'exercise' &&
                              !d.archived &&
                              (cats.isEmpty ||
                                  d.categories.any(cats.contains)) &&
                              d.name.toLowerCase().contains(
                                query.toLowerCase(),
                              ),
                        )
                        .map(
                          (d) => CheckboxListTile(
                            secondary: thumbnail(d),
                            title: Text(d.name),
                            subtitle: Text('${d.measurement} · ${d.equipment}'),
                            value:
                                selected.contains(d.id) ||
                                w.exercises.any((e) => e.definitionId == d.id),
                            onChanged:
                                w.exercises.any((e) => e.definitionId == d.id)
                                ? null
                                : (v) => set(() {
                                    v == true
                                        ? selected.add(d.id)
                                        : selected.remove(d.id);
                                  }),
                          ),
                        )
                        .toList(),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            await editDefinition(
                              c,
                              store,
                              initialCategory: cats.firstOrNull,
                            );
                            set(() {});
                          },
                          child: const Text('Custom exercise'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => guard(c, () async {
                            for (final id in selected) {
                              if (w.exercises.any(
                                (e) => e.definitionId == id,
                              )) {
                                continue;
                              }
                              final d = store.definitions.firstWhere(
                                (d) => d.id == id,
                              );
                              final e = ExerciseLog.create(d, p, w.bar);
                              final previous = store.previous(p.id, id, w.date);
                              if (previous != null &&
                                  previous.measurement == e.measurement &&
                                  previous.equipment == e.equipment) {
                                e.sets = previous.sets
                                    .map((s) => s.copy(reset: true))
                                    .toList();
                              }
                              if (e.sets.isEmpty) e.sets = [WorkingSet()];
                              w.exercises.add(e);
                            }
                            if (['rest', 'skipped'].contains(w.status)) {
                              w.status = 'planned';
                            }
                            await save();
                            if (c.mounted) Navigator.pop(c);
                          }),
                          child: Text('Add ${selected.length}'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget exerciseCard(ExerciseLog e) {
    final previous = store.previous(p.id, e.definitionId, w.date);
    final definition = store.definitions
        .where((d) => d.id == e.definitionId)
        .firstOrNull;
    final group = w.groups
        .where((g) => (g['members'] as List).contains(e.id))
        .firstOrNull;
    return Card(
      key: ValueKey(e.id),
      child: ExpansionTile(
        initiallyExpanded: w.exercises.length <= 2,
        maintainState: true,
        leading: thumbnail(definition),
        title: Text(
          e.name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${e.measurement} · ${e.completedSets}/${e.sets.length} sets${group == null ? '' : ' · ${group['type']}'}',
        ),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '${e.equipment} · ${e.unit}${e.equipment == 'Barbell' ? ' · ${number(fromMg(e.bar, e.unit))} ${e.unit} bar' : ''}',
              style: const TextStyle(fontSize: 12, color: Color(0xFFB9F36B)),
            ),
          ),
          if (previous != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Previous: ${previous.actual.take(4).map((s) => summary(previous, s)).join(' · ')}',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
          if (e.note.isNotEmpty) Text(e.note),
          for (var i = 0; i < e.sets.length; i++)
            setCard(e, e.sets[i], i, group != null),
          if (!readOnly)
            Wrap(
              spacing: 8,
              children: [
                TextButton.icon(
                  onPressed: () => change(
                    () => e.sets.add(
                      e.sets.isEmpty
                          ? WorkingSet()
                          : e.sets.last.copy(reset: true),
                    ),
                  ),
                  icon: const Icon(Icons.add),
                  label: const Text('Add working set'),
                ),
                TextButton(
                  onPressed: () => guard(context, () async {
                    if (w.date.compareTo(today()) > 0) {
                      throw const FormatException(
                        'Future workouts can only be planned.',
                      );
                    }
                    for (final s in e.sets) {
                      for (final v in s.segments) {
                        v.validate(e.measurement, e.equipment);
                      }
                    }
                    for (final s in e.sets) {
                      s.complete = true;
                    }
                    w.status = 'in progress';
                    await save();
                  }),
                  child: const Text('Confirm all sets'),
                ),
                TextButton(
                  onPressed: () => guard(context, () async {
                    final note = await ask(
                      context,
                      'Exercise note',
                      initial: e.note,
                    );
                    if (note != null) {
                      e.note = note;
                      await save();
                    }
                  }),
                  child: const Text('Note'),
                ),
                if (e.equipment == 'Barbell')
                  TextButton(
                    onPressed: () => guard(context, () async {
                      if (e.completedSets > 0) {
                        throw const FormatException(
                          'Unconfirm this exercise’s sets before changing its bar snapshot.',
                        );
                      }
                      final text = await ask(
                        context,
                        'Exercise bar (${e.unit})',
                        initial: number(fromMg(e.bar, e.unit)),
                      );
                      if (text == null) return;
                      final v = num.tryParse(text);
                      if (v == null || !v.isFinite || v < 0 || v > 1000) {
                        throw const FormatException('Invalid bar weight.');
                      }
                      e.bar = toMg(v, e.unit);
                      await save();
                    }),
                    child: const Text('Bar override'),
                  ),
                TextButton(
                  onPressed: () => guard(context, () async {
                    if (await confirm(
                      context,
                      'Remove exercise?',
                      'Remove ${e.name} and its sets from this workout?',
                    )) {
                      w.exercises.remove(e);
                      w.groups.removeWhere(
                        (g) => (g['members'] as List).contains(e.id),
                      );
                      await save();
                    }
                  }),
                  child: const Text('Remove'),
                ),
              ],
            ),
        ],
      ),
    );
  }

  String summary(ExerciseLog e, Segment s) => [
    if (usesWeight(e.measurement))
      '${number(fromMg(s.weight, e.unit))} ${e.unit}',
    if (usesReps(e.measurement)) '${s.reps} reps',
    if (usesTime(e.measurement)) '${number(s.duration / 1000)} s',
    if (usesDistance(e.measurement)) '${number(s.distance / 1000)} m',
  ].join(' × ');
  Widget setCard(ExerciseLog e, WorkingSet s, int index, bool grouped) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: s.complete ? const Color(0xFF2B3B25) : const Color(0xFF171D19),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: s.complete ? const Color(0xFF668E49) : const Color(0xFF354032),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Set ${index + 1}${grouped ? ' · Round ${s.round}' : ''}${s.segments.length > 1 ? ' · Drop set' : ''}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              if (!readOnly)
                PopupMenuButton<String>(
                  tooltip: 'Set options',
                  onSelected: (value) => guard(context, () async {
                    switch (value) {
                      case 'drop':
                        s.complete = false;
                        s.segments.add(s.segments.last.copy());
                      case 'duplicate':
                        e.sets.insert(index + 1, s.copy(reset: true));
                      case 'remove':
                        if (!await confirm(
                          context,
                          'Remove set?',
                          'Remove this working set and its stages?',
                        )) {
                          return;
                        }
                        e.sets.remove(s);
                      case 'note':
                        final note = await ask(
                          context,
                          'Set note',
                          initial: s.note,
                        );
                        if (note == null) return;
                        s.note = note;
                      case 'round':
                        final text = await ask(
                          context,
                          'Round number',
                          initial: '${s.round}',
                        );
                        if (text == null) return;
                        final n = int.tryParse(text);
                        if (n == null || n < 1 || n > 200) {
                          throw const FormatException('Round must be 1–200.');
                        }
                        s.round = n;
                    }
                    await save();
                  }),
                  itemBuilder: (c) => [
                    if (p.mode != 'Beginner' && usesWeight(e.measurement))
                      const PopupMenuItem(
                        value: 'drop',
                        child: Text('Add drop stage'),
                      ),
                    const PopupMenuItem(
                      value: 'duplicate',
                      child: Text('Duplicate set'),
                    ),
                    if (grouped)
                      const PopupMenuItem(
                        value: 'round',
                        child: Text('Round number'),
                      ),
                    const PopupMenuItem(value: 'note', child: Text('Set note')),
                    const PopupMenuItem(
                      value: 'remove',
                      child: Text('Remove set'),
                    ),
                  ],
                ),
            ],
          ),
          if (s.note.isNotEmpty)
            Text(s.note, style: const TextStyle(fontSize: 12)),
          for (var stage = 0; stage < s.segments.length; stage++)
            segmentEditor(e, s, stage),
          if (!readOnly)
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                onPressed: () => guard(context, () async {
                  if (!s.complete) {
                    if (w.date.compareTo(today()) > 0) {
                      throw const FormatException(
                        'Future workouts can be planned but not performed yet.',
                      );
                    }
                    for (final v in s.segments) {
                      v.validate(e.measurement, e.equipment);
                    }
                  }
                  s.complete = !s.complete;
                  w.status = 'in progress';
                  await save();
                }),
                icon: Icon(
                  s.complete
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                ),
                label: Text(
                  s.complete
                      ? 'Recorded · tap to unconfirm'
                      : 'Confirm working set',
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget segmentEditor(ExerciseLog e, WorkingSet s, int stage) {
    final v = s.segments[stage];
    void edit(VoidCallback action) => change(() {
      action();
      s.complete = false;
    });
    final fields = <Widget>[
      if (usesWeight(e.measurement) && e.equipment != 'Band')
        StepValue(
          label: '${loadLabel(e.equipment)} (${e.unit})',
          value: fromMg(v.weight, e.unit),
          step: fromMg(e.increment, e.unit),
          onChanged: (n) => edit(() => v.weight = toMg(n, e.unit)),
        ),
      if (usesReps(e.measurement))
        StepValue(
          label: 'Reps',
          value: v.reps,
          integer: true,
          onChanged: (n) => edit(() => v.reps = n.round()),
        ),
      if (usesTime(e.measurement))
        StepValue(
          label: 'Duration (seconds)',
          value: v.duration / 1000,
          step: 5,
          onChanged: (n) => edit(() => v.duration = (n * 1000).round()),
        ),
      if (usesDistance(e.measurement))
        StepValue(
          label: 'Distance (meters)',
          value: v.distance / 1000,
          step: 10,
          onChanged: (n) => edit(() => v.distance = (n * 1000).round()),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (s.segments.length > 1)
          Row(
            children: [
              Expanded(
                child: Text(
                  stage == 0 ? 'Initial stage' : 'Drop $stage',
                  style: const TextStyle(
                    color: Color(0xFFB9F36B),
                    fontSize: 12,
                  ),
                ),
              ),
              if (!readOnly)
                IconButton(
                  tooltip: 'Remove stage',
                  onPressed: () => edit(() => s.segments.removeAt(stage)),
                  icon: const Icon(Icons.close, size: 16),
                ),
            ],
          ),
        if (readOnly)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(
              '${summary(e, v)}${e.equipment == 'Band' ? ' · ${v.band}' : ''}',
              style: const TextStyle(fontSize: 18),
            ),
          )
        else ...[
          if (e.equipment == 'Band')
            TextButton(
              onPressed: () async {
                final band = await ask(
                  context,
                  'Band resistance label',
                  initial: v.band,
                );
                if (band != null) edit(() => v.band = band);
              },
              child: Text(v.band.isEmpty ? 'Set band resistance' : v.band),
            ),
          LayoutBuilder(
            builder: (c, constraints) => Wrap(
              spacing: 8,
              children: fields
                  .map(
                    (field) => SizedBox(
                      width: constraints.maxWidth >= 320
                          ? (constraints.maxWidth - 8) / 2
                          : constraints.maxWidth,
                      child: field,
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
        if (usesWeight(e.measurement) &&
            !['Assisted', 'Band'].contains(e.equipment))
          Text(
            'Total load: ${number(fromMg(totalLoad(v.weight, e.equipment, e.bar), e.unit))} ${e.unit}',
            style: const TextStyle(fontSize: 11, color: Color(0xFFA7B2AA)),
          ),
        const SizedBox(height: 8),
      ],
    );
  }

  Future<void> groupExercises() async {
    final selected = <String>[];
    String type = p.mode == 'Beginner' ? 'Circuit' : 'Superset';
    await showDialog<void>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Group exercises'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: type,
                    items:
                        [
                              if (p.mode != 'Beginner') 'Superset',
                              if (p.mode == 'Expert') ...[
                                'Tri-set',
                                'Giant set',
                              ],
                              if (p.mode == 'Expert' || p.circuits) 'Circuit',
                            ]
                            .map(
                              (v) => DropdownMenuItem(value: v, child: Text(v)),
                            )
                            .toList(),
                    onChanged: (v) => set(() => type = v!),
                  ),
                  const Text('Selection order determines exercise order.'),
                  for (final e in w.exercises.where(
                    (e) => !w.groups.any(
                      (g) => (g['members'] as List).contains(e.id),
                    ),
                  ))
                    CheckboxListTile(
                      title: Text(e.name),
                      subtitle: selected.contains(e.id)
                          ? Text('Position ${selected.indexOf(e.id) + 1}')
                          : null,
                      value: selected.contains(e.id),
                      onChanged: (v) => set(() {
                        v == true ? selected.add(e.id) : selected.remove(e.id);
                      }),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => guard(c, () async {
                final g = {
                  'id': newId(),
                  'type': type,
                  'members': selected.toList(),
                };
                final copy = w.copy()..groups.add(g);
                for (final e in copy.exercises.where(
                  (e) => selected.contains(e.id),
                )) {
                  for (var i = 0; i < e.sets.length; i++) {
                    e.sets[i].round = i + 1;
                  }
                }
                validateWorkout(copy);
                w = copy;
                await save();
                if (c.mounted) Navigator.pop(c);
              }),
              child: const Text('Create group'),
            ),
          ],
        ),
      ),
    );
  }

  void addRound(Json group) {
    change(() {
      var round = 0;
      for (final id in group['members']) {
        final e = w.exercises.firstWhere((e) => e.id == id);
        for (final s in e.sets) {
          if (s.round > round) round = s.round;
        }
      }
      for (final id in group['members']) {
        final e = w.exercises.firstWhere((e) => e.id == id);
        final s = e.sets.isEmpty ? WorkingSet() : e.sets.last.copy(reset: true);
        s.round = round + 1;
        e.sets.add(s);
      }
    });
  }
}
