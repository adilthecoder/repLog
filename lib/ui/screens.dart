import 'dart:math';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';
import 'package:local_auth/local_auth.dart';
import '../main.dart';
import '../data/store.dart';
import '../domain/models.dart';
import '../services/portability.dart';
import 'common.dart';
import 'forms.dart';
export 'workout.dart';

class ProfilesScreen extends ConsumerStatefulWidget {
  const ProfilesScreen({super.key});
  @override
  ConsumerState<ProfilesScreen> createState() => _ProfilesState();
}

class _ProfilesState extends ConsumerState<ProfilesScreen> {
  bool archived = false;
  @override
  Widget build(BuildContext context) {
    final store = ref.watch(storeProvider);
    return ListenableBuilder(
      listenable: store,
      builder: (c, _) => Scaffold(
        appBar: AppBar(
          title: const Text(
            'RepLog',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          actions: [
            PopupMenuButton<String>(
              tooltip: 'Profile options',
              onSelected: (value) {
                if (value == 'import') {
                  importData(context, store);
                } else {
                  setState(() => archived = !archived);
                }
              },
              itemBuilder: (c) => [
                const PopupMenuItem(
                  value: 'import',
                  child: Text('Import backup'),
                ),
                PopupMenuItem(
                  value: 'archived',
                  child: Text(
                    archived
                        ? 'Hide archived profiles'
                        : 'Show archived profiles',
                  ),
                ),
              ],
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            titleBlock(
              'Train. Log. Repeat.',
              'Your training.\nYour records.',
              'An offline logbook for you and the people you train.',
            ),
            for (final p in store.profiles.where(
              (p) => archived || !p.archived,
            ))
              Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.all(16),
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFFB9F36B),
                    foregroundColor: const Color(0xFF111513),
                    child: Text(
                      p.name.isEmpty
                          ? '?'
                          : p.name.substring(0, 1).toUpperCase(),
                    ),
                  ),
                  title: Text(
                    p.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${p.mode} · ${p.unit} · ${store.days.where((w) => w.profileId == p.id && w.status == 'completed').length} workouts${p.archived ? ' · Archived' : ''}',
                  ),
                  trailing: IconButton(
                    tooltip: 'Edit profile',
                    icon: const Icon(Icons.more_horiz),
                    onPressed: () => editProfile(context, store, profile: p),
                  ),
                  onTap: () => context.go('/profile/${p.id}'),
                ),
              ),
            if (store.profiles.isEmpty)
              empty(
                'Start with a profile',
                'Just a name. No registration, no internet required.',
              ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => editProfile(context, store),
              icon: const Icon(Icons.add),
              label: const Text('Create workout profile'),
            ),
            const SizedBox(height: 16),
            const Text(
              'Stored on this device. Export a backup before changing phones.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFFA7B2AA)),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> importData(
  BuildContext context,
  LogStore store,
) => guard(context, () async {
  final bytes = await Portability.pick();
  if (bytes == null || !context.mounted) return;
  final password = await ask(
    context,
    'Backup password',
    secret: true,
    hint: 'Leave empty for an unencrypted export',
  );
  if (password == null) return;
  final data = await Portability.decode(bytes, password);
  if (!context.mounted) return;
  if (!await confirm(
    context,
    'Import preview',
    '${(data['profiles'] as List).length} profiles\n${(data['days'] as List).length} workout days\n${(data['templates'] as List).length} templates\n\nImport as independent copies. Existing profiles and histories will remain intact. Imported reminders start disabled.',
    action: 'Import copies',
  )) {
    return;
  }
  await store.importCopy(data);
  if (context.mounted) {
    message(
      context,
      'Import complete. Copies are available on the profiles screen.',
    );
  }
});
Future<void> exportData(
  BuildContext context,
  LogStore store, {
  String? profileId,
  bool range = false,
}) => guard(context, () async {
  String? start, end;
  if (range) {
    start = await chooseDate(context);
    if (start == null || !context.mounted) return;
    end = await chooseDate(context, initial: start);
    if (end == null) return;
    if (end.compareTo(start) < 0) {
      throw const FormatException('End date must follow start date.');
    }
  }
  if (!context.mounted) return;
  final password = await ask(
    context,
    'Encrypt this export',
    secret: true,
    hint: '8+ characters; empty saves readable JSON',
  );
  if (password == null || !context.mounted) return;
  if (password.isEmpty &&
      !await confirm(
        context,
        'Unencrypted export',
        'Anyone with this file can read the workout records and images. Continue?',
        action: 'Export readable file',
      )) {
    return;
  }
  final data = await store.export(profileId: profileId, start: start, end: end);
  final saved = await Portability.save(data, password);
  if (context.mounted && saved) {
    message(
      context,
      'Export saved. Keep the password safe; it cannot be recovered.',
    );
  }
});

class ProfileScreen extends ConsumerStatefulWidget {
  final String id;
  final int initialTab;
  const ProfileScreen({super.key, required this.id, this.initialTab = 0});
  @override
  ConsumerState<ProfileScreen> createState() => _ProfileState();
}

class _ProfileState extends ConsumerState<ProfileScreen> {
  late int tab;
  String query = '', historyExercise = '', historyCategory = '';
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  String? from, to;
  bool showCategories = false;
  bool showArchivedDefinitions = false;
  @override
  void initState() {
    super.initState();
    tab = widget.initialTab.clamp(0, 4);
  }

  @override
  void didUpdateWidget(ProfileScreen old) {
    super.didUpdateWidget(old);
    if (widget.initialTab != old.initialTab) {
      tab = widget.initialTab.clamp(0, 4);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(storeProvider);
    return ListenableBuilder(
      listenable: store,
      builder: (c, _) {
        final p = store.profiles.where((p) => p.id == widget.id).firstOrNull;
        if (p == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Profile unavailable')),
            body: Center(
              child: TextButton(
                onPressed: () => context.go('/'),
                child: const Text('Back to profiles'),
              ),
            ),
          );
        }
        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: tab == 3 ? 'Back to More' : 'Profiles',
              onPressed: () =>
                  tab == 3 ? setState(() => tab = 4) : context.go('/'),
              icon: Icon(tab == 3 ? Icons.arrow_back : Icons.people_outline),
            ),
            title: Text(tab == 3 ? 'Exercise library' : p.name),
          ),
          body: SafeArea(
            child: switch (tab) {
              0 => todayView(store, p),
              1 => historyView(store, p),
              2 => ProgressView(store: store, profile: p),
              3 => libraryView(store),
              _ => settingsView(store, p),
            },
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: tab >= 3 ? 3 : tab,
            onDestinationSelected: (v) => setState(() => tab = v == 3 ? 4 : v),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.fitness_center),
                label: 'Today',
              ),
              NavigationDestination(
                icon: Icon(Icons.calendar_month),
                label: 'History',
              ),
              NavigationDestination(
                icon: Icon(Icons.show_chart),
                label: 'Progress',
              ),
              NavigationDestination(
                icon: Icon(Icons.more_horiz),
                label: 'More',
              ),
            ],
          ),
        );
      },
    );
  }

  Widget todayView(LogStore store, Profile p) {
    final w = store.day(p.id, today());
    final completed =
        store.days
            .where((d) => d.profileId == p.id && d.status == 'completed')
            .toList()
          ..sort((a, b) => b.date.compareTo(a.date));
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        titleBlock(
          today(),
          'Today',
          w == null
              ? 'Your next session starts here.'
              : '${w.completedSets} working sets recorded · ${w.status}',
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.fitness_center, color: Color(0xFFB9F36B)),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Today’s workout',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    statusChip(w?.status ?? 'unrecorded'),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  w == null
                      ? 'Choose exercises and record your sets.'
                      : w.status == 'rest'
                      ? 'A day to recover. Start a workout if your plans change.'
                      : w.status == 'skipped'
                      ? 'Marked as skipped. You can still log a workout.'
                      : w.exercises.map((e) => e.name).take(3).join(' · '),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () =>
                        context.push('/workout/${p.id}/${today()}'),
                    icon: const Icon(Icons.arrow_forward),
                    label: Text(
                      w == null || ['rest', 'skipped'].contains(w.status)
                          ? 'Start workout'
                          : w.status == 'completed'
                          ? 'View workout'
                          : 'Continue workout',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: PopupMenuButton<String>(
            tooltip: 'Other day options',
            onSelected: (value) async {
              if (value == 'date') {
                final date = await chooseDate(context);
                if (date != null && mounted) {
                  context.push('/workout/${p.id}/$date');
                }
              } else {
                await markDay(store, p, value);
              }
            },
            itemBuilder: (c) => const [
              PopupMenuItem(value: 'date', child: Text('Choose another date')),
              PopupMenuItem(value: 'rest', child: Text('Mark rest day')),
              PopupMenuItem(value: 'skipped', child: Text('Mark skipped')),
            ],
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 16, horizontal: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Other day options'),
                  SizedBox(width: 8),
                  Icon(Icons.expand_more),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        Card(
          child: ExpansionTile(
            key: PageStorageKey('templates-${p.id}'),
            title: const Text('Use a saved workout'),
            subtitle: const Text('Templates and your last session'),
            childrenPadding: const EdgeInsets.all(12),
            children: [
              for (final t in store.templates.where((t) => t.profileId == p.id))
                Card(
                  child: ListTile(
                    title: Text(t.name),
                    subtitle: Text('${t.workout.exercises.length} exercises'),
                    onTap: () => applyWorkout(store, p, t.workout),
                    trailing: IconButton(
                      tooltip: 'Delete template',
                      onPressed: () => guard(context, () async {
                        if (await confirm(
                          context,
                          'Delete template?',
                          'Existing workouts will be preserved.',
                          action: 'Delete',
                        )) {
                          await store.deleteTemplate(t.id);
                        }
                      }),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ),
                ),
              if (!store.templates.any((t) => t.profileId == p.id))
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'Save a workout as a template to reuse its exercises and set targets.',
                  ),
                ),
              if (completed.isNotEmpty)
                OutlinedButton.icon(
                  onPressed: () => applyWorkout(store, p, completed.first),
                  icon: const Icon(Icons.repeat),
                  label: Text('Repeat last workout · ${completed.first.date}'),
                ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(
          '${completed.length} completed workouts',
          style: const TextStyle(color: Color(0xFFB9F36B)),
        ),
      ],
    );
  }

  Future<void> markDay(LogStore store, Profile p, String status) =>
      guard(context, () async {
        final w =
            store.day(p.id, today())?.copy() ??
            Workout(profileId: p.id, date: today());
        if (w.completedSets > 0) {
          throw const FormatException(
            'This day has recorded sets. Edit the workout first.',
          );
        }
        if (w.exercises.isNotEmpty &&
            !await confirm(
              context,
              'Mark $status?',
              'This will remove today’s unperformed plan.',
            )) {
          return;
        }
        w.exercises = [];
        w.groups = [];
        w.status = status;
        await store.saveWorkout(w);
        await ref.read(remindersProvider).refresh(store);
      });
  Future<void> applyWorkout(
    LogStore store,
    Profile p,
    Workout source,
  ) => guard(context, () async {
    final date = await chooseDate(context);
    if (date == null) return;
    if (store.day(p.id, date) != null) {
      throw const FormatException(
        'That date already has an entry. Choose an empty date or edit the existing workout.',
      );
    }
    final w = source.repeat(date)..profileId = p.id;
    await store.saveWorkout(w);
    if (mounted) context.push('/workout/${p.id}/$date');
  });
  Widget historyView(LogStore store, Profile p) {
    final historyStart = store.days
        .where((d) => d.profileId == p.id)
        .map((d) => d.date)
        .fold<String>(
          p.created,
          (earliest, date) => date.compareTo(earliest) < 0 ? date : earliest,
        );
    final length = DateTime(month.year, month.month + 1, 0).day;
    final dates =
        List.generate(
              length,
              (i) => dateKey(DateTime(month.year, month.month, i + 1)),
            ).reversed
            .where(
              (d) =>
                  d.compareTo(historyStart) >= 0 &&
                  (from == null || d.compareTo(from!) >= 0) &&
                  (to == null || d.compareTo(to!) <= 0),
            )
            .where((d) {
              final w = store.day(p.id, d);
              return (historyExercise.isEmpty ||
                      (w?.exercises.any(
                            (e) => e.definitionId == historyExercise,
                          ) ??
                          false)) &&
                  (historyCategory.isEmpty ||
                      (w?.exercises.any(
                            (e) => e.categories.contains(historyCategory),
                          ) ??
                          false));
            })
            .toList();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        titleBlock(
          'Every day matters',
          'Training history',
          'Blank days stay unrecorded. Rest is part of your record.',
        ),
        Row(
          children: [
            IconButton(
              onPressed: () =>
                  setState(() => month = DateTime(month.year, month.month - 1)),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                '${month.year} / ${month.month.toString().padLeft(2, '0')}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 20),
              ),
            ),
            IconButton(
              onPressed: () =>
                  setState(() => month = DateTime(month.year, month.month + 1)),
              icon: const Icon(Icons.chevron_right),
            ),
            IconButton(
              tooltip: 'Jump to date',
              onPressed: () async {
                final date = await chooseDate(context);
                if (date != null) {
                  setState(
                    () => month = DateTime(
                      DateTime.parse(date).year,
                      DateTime.parse(date).month,
                    ),
                  );
                }
              },
              icon: const Icon(Icons.event),
            ),
          ],
        ),
        DropdownButtonFormField<String>(
          initialValue: historyExercise,
          decoration: const InputDecoration(labelText: 'Exercise filter'),
          isExpanded: true,
          items: [
            const DropdownMenuItem(value: '', child: Text('All exercises')),
            ...store.definitions
                .where((d) => d.kind == 'exercise')
                .map((d) => DropdownMenuItem(value: d.id, child: Text(d.name))),
          ],
          onChanged: (v) => setState(() => historyExercise = v!),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: historyCategory,
          decoration: const InputDecoration(labelText: 'Category filter'),
          isExpanded: true,
          items: [
            const DropdownMenuItem(value: '', child: Text('All categories')),
            ...store.definitions
                .where((d) => d.kind == 'category')
                .map((d) => DropdownMenuItem(value: d.id, child: Text(d.name))),
          ],
          onChanged: (v) => setState(() => historyCategory = v!),
        ),
        Wrap(
          spacing: 8,
          children: [
            TextButton(
              onPressed: () async {
                final date = await chooseDate(context);
                if (date != null) setState(() => from = date);
              },
              child: Text('From: ${from ?? 'any'}'),
            ),
            TextButton(
              onPressed: () async {
                final date = await chooseDate(context);
                if (date != null) setState(() => to = date);
              },
              child: Text('To: ${to ?? 'any'}'),
            ),
            TextButton(
              onPressed: () => setState(() {
                from = null;
                to = null;
                historyCategory = '';
                historyExercise = '';
              }),
              child: const Text('Reset'),
            ),
          ],
        ),
        for (final date in dates)
          Builder(
            builder: (c) {
              final w = store.day(p.id, date);
              return Card(
                child: ListTile(
                  title: Text(date),
                  subtitle: Text(
                    w == null
                        ? 'No entry'
                        : w.exercises.isEmpty
                        ? w.status
                        : '${w.completedSets} sets · ${w.exercises.map((e) => e.name).take(2).join(', ')}',
                  ),
                  trailing: statusChip(w?.status ?? 'unrecorded'),
                  onTap: () => context.push('/workout/${p.id}/$date'),
                ),
              );
            },
          ),
        if (dates.isEmpty)
          empty('No days match', 'Change the month or clear the filters.'),
      ],
    );
  }

  Widget libraryView(LogStore store) {
    final defs = store.definitions
        .where(
          (d) =>
              d.kind == (showCategories ? 'category' : 'exercise') &&
              (showArchivedDefinitions || !d.archived) &&
              d.name.toLowerCase().contains(query.toLowerCase()),
        )
        .toList();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        titleBlock(
          'Configure once',
          'Exercise library',
          'Shared across profiles. Your recorded history stays unchanged.',
        ),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Exercises')),
            ButtonSegment(value: true, label: Text('Categories')),
          ],
          selected: {showCategories},
          onSelectionChanged: (v) => setState(() => showCategories = v.first),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Show archived entries'),
          value: showArchivedDefinitions,
          onChanged: (v) => setState(() => showArchivedDefinitions = v),
        ),
        const SizedBox(height: 16),
        TextField(
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Find in library',
          ),
          onChanged: (v) => setState(() => query = v),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => editDefinition(
            context,
            store,
            kind: showCategories ? 'category' : 'exercise',
          ),
          icon: const Icon(Icons.add),
          label: Text('Create ${showCategories ? 'category' : 'exercise'}'),
        ),
        for (final d in defs)
          Card(
            child: ListTile(
              leading: thumbnail(d),
              title: Text(d.name),
              subtitle: Text(
                showCategories
                    ? '${store.definitions.where((e) => e.categories.contains(d.id) && !e.archived).length} exercises'
                    : '${d.measurement} · ${d.equipment}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showCategories
                  ? categoryDetail(store, d)
                  : editDefinition(context, store, definition: d),
            ),
          ),
        if (defs.isEmpty)
          empty(
            'Nothing here yet',
            'Create a custom entry or change your search.',
          ),
      ],
    );
  }

  Future<void> categoryDetail(LogStore store, Definition cat) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(c).height * .8,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  cat.name,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    await editDefinition(c, store, definition: cat);
                    set(() {});
                  },
                  child: const Text('Edit category / image'),
                ),
                TextButton.icon(
                  onPressed: () async {
                    await editDefinition(c, store, initialCategory: cat.id);
                    set(() {});
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('Create exercise here'),
                ),
                for (final d in store.definitions.where(
                  (d) => d.kind == 'exercise' && !d.archived,
                ))
                  CheckboxListTile(
                    title: Text(d.name),
                    value: d.categories.contains(cat.id),
                    onChanged: (v) => guard(c, () async {
                      final copy = Definition.fromJson(cloneJson(d.toJson()));
                      v == true
                          ? copy.categories.add(cat.id)
                          : copy.categories.remove(cat.id);
                      await store.saveDefinition(copy);
                      set(() {});
                    }),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget settingsView(LogStore store, Profile p) {
    final memberships =
        store.memberships.where((m) => m.profileId == p.id).toList()
          ..sort((a, b) => (a.archived ? 1 : 0).compareTo(b.archived ? 1 : 0));
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        titleBlock(
          'Your logbook',
          'More',
          'Your profile and supporting tools.',
        ),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: const Text('Profile preferences'),
                onTap: () => editProfile(context, store, profile: p),
              ),
              ListTile(
                leading: const Icon(Icons.fitness_center),
                title: const Text('Exercise library'),
                subtitle: const Text('Exercises and categories'),
                onTap: () => setState(() => tab = 3),
              ),
            ],
          ),
        ),
        Card(
          child: ExpansionTile(
            key: PageStorageKey('memberships-${p.id}'),
            title: const Text('Memberships'),
            subtitle: const Text('Gym fees and payment history'),
            childrenPadding: const EdgeInsets.all(12),
            children: [
              for (final m in memberships)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            m.gym,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          subtitle: Text(
                            '${m.archived ? 'Archived · ' : ''}Joined ${m.joined}',
                          ),
                          trailing: IconButton(
                            tooltip: 'Edit membership',
                            onPressed: () => editMembership(
                              context,
                              store,
                              p,
                              membership: m,
                            ),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                        ),
                        Text(
                          '${m.currency} ${number(m.fee / 100)}',
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFB9F36B),
                          ),
                        ),
                        Text('Next due ${m.due}'),
                        Wrap(
                          spacing: 8,
                          children: [
                            if (!m.archived)
                              FilledButton(
                                onPressed: () => guard(context, () async {
                                  if (!await confirm(
                                    context,
                                    'Record payment?',
                                    '${m.currency} ${number(m.fee / 100)} for the billing date ${m.due}.',
                                    action: 'Mark paid',
                                  )) {
                                    return;
                                  }
                                  final copy = Membership.fromJson(
                                    cloneJson(m.toJson()),
                                  )..pay();
                                  await store.saveMembership(copy);
                                  await ref
                                      .read(remindersProvider)
                                      .refresh(store);
                                }),
                                child: const Text('Mark as paid'),
                              ),
                            if (m.payments.isNotEmpty)
                              TextButton(
                                onPressed: () => guard(context, () async {
                                  if (await confirm(
                                    context,
                                    'Undo latest payment?',
                                    'Restore the previous billing due date.',
                                  )) {
                                    final copy = Membership.fromJson(
                                      cloneJson(m.toJson()),
                                    )..undo();
                                    await store.saveMembership(copy);
                                    await ref
                                        .read(remindersProvider)
                                        .refresh(store);
                                  }
                                }),
                                child: const Text('Undo latest'),
                              ),
                          ],
                        ),
                        if (m.payments.isNotEmpty)
                          ExpansionTile(
                            title: Text('${m.payments.length} payments'),
                            children: [
                              for (final payment in m.payments.reversed)
                                ListTile(
                                  title: Text(
                                    '${payment['currency']} ${number(payment['fee'] / 100)}',
                                  ),
                                  subtitle: Text(
                                    'Paid ${payment['date']} · Due ${payment['due']}',
                                  ),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              OutlinedButton.icon(
                onPressed: () => editMembership(context, store, p),
                icon: const Icon(Icons.add),
                label: const Text('Add membership'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Card(
          child: Column(
            children: [
              ListTile(
                title: const Text('Local reminders'),
                subtitle: const Text(
                  'Opt-in · next 30 days refreshed when you open RepLog',
                ),
                leading: const Icon(Icons.notifications_none),
                onTap: () => reminderSettings(store, p),
              ),
              ListTile(
                title: const Text('Device authentication lock'),
                subtitle: const Text(
                  'Protect app access using your device credentials',
                ),
                leading: const Icon(Icons.lock_outline),
                onTap: () => lockSettings(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Card(
          child: ExpansionTile(
            key: PageStorageKey('backups-${p.id}'),
            title: const Text('Backup & restore'),
            subtitle: const Text('Export or import your records'),
            children: [
              ListTile(
                title: const Text('Export this profile'),
                leading: const Icon(Icons.ios_share),
                onTap: () => exportData(context, store, profileId: p.id),
              ),
              ListTile(
                title: const Text('Export selected date range'),
                leading: const Icon(Icons.date_range),
                onTap: () =>
                    exportData(context, store, profileId: p.id, range: true),
              ),
              ListTile(
                title: const Text('Back up all profiles'),
                leading: const Icon(Icons.save_alt),
                onTap: () => exportData(context, store),
              ),
              ListTile(
                title: const Text('Import / restore as copies'),
                leading: const Icon(Icons.file_open_outlined),
                onTap: () => importData(context, store),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'RepLog 1.1 · Train. Log. Repeat.\nNo registration, ads, analytics or cloud sync.\nThe app lock does not encrypt the local database. Encrypted exports protect portable files.\nTemporary RL branding; approved source artwork was unavailable.',
          style: TextStyle(color: Color(0xFFA7B2AA), fontSize: 12),
        ),
      ],
    );
  }

  Future<void> lockSettings() => guard(context, () async {
    const secure = FlutterSecureStorage();
    final enabled = await secure.read(key: 'appLock') == 'true';
    if (!mounted) return;
    if (!await confirm(
      context,
      enabled ? 'Disable app lock?' : 'Enable app lock?',
      'Use the device screen lock or biometrics. This protects access through RepLog; profiles are not separate secure accounts.',
    )) {
      return;
    }
    final auth = LocalAuthentication();
    if (!await auth.isDeviceSupported()) {
      throw const FormatException('Set up a device screen lock first.');
    }
    if (await auth.authenticate(
      localizedReason: enabled
          ? 'Disable RepLog app lock'
          : 'Enable RepLog app lock',
    )) {
      await secure.write(key: 'appLock', value: (!enabled).toString());
      if (mounted) {
        message(
          context,
          enabled
              ? 'App lock disabled.'
              : 'App lock enabled. It applies when you leave and return.',
        );
      }
    }
  });
  Future<void> reminderSettings(LogStore store, Profile p) async {
    final copy = Profile.fromJson(cloneJson(p.toJson()));
    final pref = copy.reminders;
    await showDialog<void>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Optional reminders'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final pair in [
                  ['plan', 'Plan tomorrow'],
                  ['log', 'Record today'],
                  ['fee', 'Membership due'],
                ])
                  SwitchListTile(
                    title: Text(pair[1]),
                    value: pref[pair[0]] == true,
                    onChanged: (v) => set(() => pref[pair[0]] = v),
                  ),
                ListTile(
                  title: const Text('Workout reminder time'),
                  subtitle: Text(
                    '${pref['hour'].toString().padLeft(2, '0')}:${pref['minute'].toString().padLeft(2, '0')}',
                  ),
                  onTap: () async {
                    final time = await showTimePicker(
                      context: c,
                      initialTime: TimeOfDay(
                        hour: pref['hour'],
                        minute: pref['minute'],
                      ),
                    );
                    if (time != null) {
                      set(() {
                        pref['hour'] = time.hour;
                        pref['minute'] = time.minute;
                      });
                    }
                  },
                ),
                Wrap(
                  children: [
                    for (var day = 1; day <= 7; day++)
                      FilterChip(
                        label: Text(
                          [
                            'Mon',
                            'Tue',
                            'Wed',
                            'Thu',
                            'Fri',
                            'Sat',
                            'Sun',
                          ][day - 1],
                        ),
                        selected: (pref['days'] as List).contains(day),
                        onSelected: (v) => set(() {
                          v
                              ? (pref['days'] as List).add(day)
                              : (pref['days'] as List).remove(day);
                        }),
                      ),
                  ],
                ),
                DropdownButtonFormField<int>(
                  initialValue: pref['before'],
                  decoration: const InputDecoration(
                    labelText: 'Membership lead days (also on due day)',
                  ),
                  items: [1, 2, 3, 5, 7, 14]
                      .map(
                        (n) =>
                            DropdownMenuItem(value: n, child: Text('$n days')),
                      )
                      .toList(),
                  onChanged: (v) => pref['before'] = v,
                ),
                const Text(
                  'Generic lock-screen text. Android may delay delivery. Open RepLog at least monthly to renew workout schedules.',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => guard(c, () async {
                final service = ref.read(remindersProvider);
                if (!service.ready) await service.initialize();
                if ((pref['plan'] == true ||
                        pref['log'] == true ||
                        pref['fee'] == true) &&
                    !await service.permission()) {
                  throw const FormatException(
                    'Notifications are disabled in Android settings.',
                  );
                }
                await store.saveProfile(copy);
                await service.refresh(store);
                if (c.mounted) Navigator.pop(c);
              }),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}

class ProgressView extends StatefulWidget {
  final LogStore store;
  final Profile profile;
  const ProgressView({super.key, required this.store, required this.profile});
  @override
  State<ProgressView> createState() => _ProgressState();
}

class _ProgressState extends State<ProgressView> {
  int period = 0;
  final metrics = <String, String>{};
  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    final defs = widget.store.definitions
        .where((d) => d.kind == 'exercise')
        .toList();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        titleBlock(
          'Progress you earned',
          'Your progress',
          'Only confirmed working sets from completed workouts.',
        ),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<int>(
                initialValue: period,
                items: const [
                  DropdownMenuItem(value: 0, child: Text('All time')),
                  DropdownMenuItem(value: 30, child: Text('Last 30 days')),
                  DropdownMenuItem(value: 90, child: Text('Last 90 days')),
                ],
                onChanged: (v) => setState(() => period = v!),
              ),
            ),
            const SizedBox(width: 12),
            OutlinedButton(
              onPressed: () => pinDialog(defs),
              child: const Text('Customize'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (p.pins.isEmpty)
          empty(
            'Choose what matters',
            'Pin exercises to compare your performance over time.',
            icon: Icons.insights,
          ),
        for (final id in p.pins) chart(id),
      ],
    );
  }

  Future<void> pinDialog(List<Definition> defs) async {
    final p = Profile.fromJson(cloneJson(widget.profile.toJson()));
    await showDialog<void>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Pinned exercises'),
          content: SizedBox(
            width: 400,
            height: 400,
            child: ListView(
              children: defs
                  .map(
                    (d) => CheckboxListTile(
                      title: Text(d.name),
                      value: p.pins.contains(d.id),
                      onChanged: (v) => set(() {
                        v == true ? p.pins.add(d.id) : p.pins.remove(d.id);
                      }),
                    ),
                  )
                  .toList(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => guard(c, () async {
                await widget.store.saveProfile(p);
                if (c.mounted) Navigator.pop(c);
              }),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Widget chart(String id) {
    final records = <({String date, ExerciseLog exercise})>[];
    for (final w in widget.store.days.where(
      (w) =>
          w.profileId == widget.profile.id &&
          w.status == 'completed' &&
          (period == 0 ||
              w.date.compareTo(
                    dateKey(DateTime.now().subtract(Duration(days: period))),
                  ) >=
                  0),
    )) {
      for (final e in w.exercises.where(
        (e) => e.definitionId == id && e.actual.isNotEmpty,
      )) {
        records.add((date: w.date, exercise: e));
      }
    }
    records.sort((a, b) => a.date.compareTo(b.date));
    final name =
        widget.store.definitions.where((d) => d.id == id).firstOrNull?.name ??
        'Archived exercise';
    if (records.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text('$name\nNo completed performance in this period.'),
        ),
      );
    }
    final newest = records.last.exercise;
    final comparable = records
        .where((r) => r.exercise.signature == newest.signature)
        .toList();
    final options = [
      if (usesWeight(newest.measurement) && newest.equipment != 'Band')
        newest.equipment == 'Assisted' ? 'Assistance' : 'Max load',
      if (usesReps(newest.measurement)) 'Max reps',
      if (usesReps(newest.measurement)) 'Total reps',
      if (usesTime(newest.measurement)) ...[
        'Longest duration',
        'Total duration',
      ],
      if (usesDistance(newest.measurement)) ...[
        'Max distance',
        'Total distance',
      ],
      if (usesWeight(newest.measurement) &&
          usesReps(newest.measurement) &&
          !['Assisted', 'Band'].contains(newest.equipment))
        'Volume',
    ];
    if (options.isEmpty) return const SizedBox.shrink();
    final metric = options.contains(metrics[id]) ? metrics[id]! : options.first;
    final assistanceReps = newest.actual.last.reps;
    if (metric == 'Assistance') {
      comparable.removeWhere(
        (r) => !r.exercise.actual.any((s) => s.reps == assistanceReps),
      );
    }
    double value(ExerciseLog e) {
      final values = metric == 'Assistance'
          ? e.actual.where((s) => s.reps == assistanceReps).toList()
          : e.actual;
      return switch (metric) {
        'Max load' => fromMg(
          values.map((s) => s.weight).reduce(max),
          widget.profile.unit,
        ),
        'Assistance' => fromMg(
          values.map((s) => s.weight).reduce(min),
          widget.profile.unit,
        ),
        'Max reps' => values.map((s) => s.reps).reduce(max).toDouble(),
        'Total reps' => values.fold<double>(0, (a, s) => a + s.reps),
        'Longest duration' => values.map((s) => s.duration).reduce(max) / 1000,
        'Total duration' =>
          values.fold<double>(0, (a, s) => a + s.duration) / 1000,
        'Max distance' => values.map((s) => s.distance).reduce(max) / 1000,
        'Total distance' =>
          values.fold<double>(0, (a, s) => a + s.distance) / 1000,
        _ => fromMg(e.volume, widget.profile.unit),
      };
    }

    final values = comparable.map((r) => value(r.exercise)).toList();
    final best = values.reduce(metric == 'Assistance' ? min : max);
    final unit = switch (metric) {
      'Max load' || 'Assistance' => widget.profile.unit,
      'Volume' => '${widget.profile.unit}·reps',
      'Longest duration' || 'Total duration' => 's',
      'Max distance' || 'Total distance' => 'm',
      _ => 'reps',
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            Text(
              '${newest.equipment} · ${loadLabel(newest.equipment)}${newest.equipment == 'Barbell' ? ' · ${number(fromMg(newest.bar, widget.profile.unit))} ${widget.profile.unit} bar' : ''}',
              style: const TextStyle(fontSize: 12),
            ),
            DropdownButton<String>(
              isExpanded: true,
              value: metric,
              items: options
                  .map((o) => DropdownMenuItem(value: o, child: Text(o)))
                  .toList(),
              onChanged: (v) => setState(() => metrics[id] = v!),
            ),
            Text(
              '${number(values.last)} $unit',
              style: const TextStyle(
                fontSize: 30,
                color: Color(0xFFB9F36B),
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 140,
              child: LineChart(
                LineChartData(
                  minX: 0,
                  maxX: max(1, values.length - 1).toDouble(),
                  minY: 0,
                  maxY: max(1, values.reduce(max) * 1.15),
                  titlesData: const FlTitlesData(show: false),
                  borderData: FlBorderData(show: false),
                  gridData: const FlGridData(
                    show: true,
                    drawVerticalLine: false,
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: List.generate(
                        values.length,
                        (i) => FlSpot(i.toDouble(), values[i]),
                      ),
                      color: const Color(0xFFB9F36B),
                      barWidth: 3,
                      isCurved: false,
                      dotData: const FlDotData(show: true),
                    ),
                  ],
                ),
              ),
            ),
            Text('First ${number(values.first)} · Best ${number(best)} $unit'),
            Text(
              '${comparable.first.date} → ${comparable.last.date}',
              style: const TextStyle(fontSize: 12),
            ),
            if (comparable.length != records.length)
              const Text(
                'Other equipment/bar configurations are excluded.',
                style: TextStyle(fontSize: 12),
              ),
            if (metric == 'Assistance')
              Text(
                'Assistance compared at $assistanceReps reps. Lower is better.',
                style: const TextStyle(fontSize: 12),
              ),
          ],
        ),
      ),
    );
  }
}
