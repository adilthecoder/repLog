import 'package:flutter/material.dart';
import '../data/store.dart';
import '../domain/models.dart';
import '../services/portability.dart';
import 'common.dart';

Future<void> editProfile(
  BuildContext context,
  LogStore store, {
  Profile? profile,
}) async {
  final p = profile == null
      ? Profile(name: '')
      : Profile.fromJson(cloneJson(profile.toJson()));
  final name = TextEditingController(text: p.name);
  final bar = TextEditingController(text: number(fromMg(p.bar, p.unit)));
  await showDialog<void>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: Text(profile == null ? 'Create profile' : 'Profile preferences'),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Profile name'),
                  maxLength: 100,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: p.unit,
                  decoration: const InputDecoration(labelText: 'Weight unit'),
                  items: ['kg', 'lb']
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) => set(() {
                    final old = num.tryParse(bar.text) ?? 0;
                    p.bar = toMg(old, p.unit);
                    p.unit = v!;
                    bar.text = number(fromMg(p.bar, p.unit));
                  }),
                ),
                const SizedBox(height: 12),
                ExpansionTile(
                  title: const Text('Training preferences'),
                  subtitle: const Text(
                    'Advanced sets, equipment and profile options',
                  ),
                  tilePadding: EdgeInsets.zero,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: p.mode,
                      decoration: const InputDecoration(
                        labelText: 'Training mode',
                      ),
                      items: ['Beginner', 'Advanced', 'Expert']
                          .map(
                            (s) => DropdownMenuItem(value: s, child: Text(s)),
                          )
                          .toList(),
                      onChanged: (v) => set(() => p.mode = v!),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: bar,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Default bar weight (${p.unit})',
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Enable circuits'),
                      value: p.circuits,
                      onChanged: (v) => set(() => p.circuits = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Trainer-managed profile'),
                      subtitle: const Text('Reminders start disabled'),
                      value: p.trainer,
                      onChanged: (v) => set(() => p.trainer = v),
                    ),
                    if (profile != null)
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Archived'),
                        value: p.archived,
                        onChanged: (v) => set(() => p.archived = v),
                      ),
                  ],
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
              final value = num.tryParse(bar.text);
              if (value == null ||
                  !value.isFinite ||
                  value < 0 ||
                  value > 1000) {
                throw const FormatException(
                  'Enter a bar weight between 0 and 1000.',
                );
              }
              p.name = name.text.trim();
              p.bar = toMg(value, p.unit);
              await store.saveProfile(p);
              if (c.mounted) Navigator.pop(c);
            }),
            child: const Text('Save profile'),
          ),
        ],
      ),
    ),
  );
}

Future<void> editDefinition(
  BuildContext context,
  LogStore store, {
  Definition? definition,
  String kind = 'exercise',
  String? initialCategory,
}) async {
  final d = definition == null
      ? Definition(
          name: '',
          kind: kind,
          categories: initialCategory == null ? [] : [initialCategory],
        )
      : Definition.fromJson(cloneJson(definition.toJson()));
  final name = TextEditingController(text: d.name);
  final increment = TextEditingController(
    text: number(fromMg(d.increment, 'kg')),
  );
  await showDialog<void>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: Text('${definition == null ? 'New' : 'Edit'} ${d.kind}'),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(child: thumbnail(d)),
                Center(
                  child: Wrap(
                    children: [
                      TextButton.icon(
                        onPressed: () => guard(c, () async {
                          final image = await Portability.image();
                          if (image != null) set(() => d.image = image);
                        }),
                        icon: const Icon(Icons.add_photo_alternate_outlined),
                        label: const Text('Choose image'),
                      ),
                      if (d.image != null)
                        TextButton(
                          onPressed: () => set(() => d.image = null),
                          child: const Text('Remove'),
                        ),
                    ],
                  ),
                ),
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Name'),
                  maxLength: 100,
                ),
                if (d.kind == 'exercise') ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: d.measurement,
                    decoration: const InputDecoration(labelText: 'Measurement'),
                    items: measurements
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged: (v) => set(() => d.measurement = v!),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: d.equipment,
                    decoration: const InputDecoration(
                      labelText: 'Equipment / weight convention',
                    ),
                    items: equipmentTypes
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged: (v) => set(() => d.equipment = v!),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: increment,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Weight step (kg)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text('Categories'),
                  Wrap(
                    spacing: 6,
                    children: store.definitions
                        .where((x) => x.kind == 'category' && !x.archived)
                        .map(
                          (cat) => FilterChip(
                            label: Text(cat.name),
                            selected: d.categories.contains(cat.id),
                            onSelected: (v) => set(() {
                              v
                                  ? d.categories.add(cat.id)
                                  : d.categories.remove(cat.id);
                            }),
                          ),
                        )
                        .toList(),
                  ),
                ],
                if (definition != null)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Archived'),
                    subtitle: const Text('History is preserved'),
                    value: d.archived,
                    onChanged: (v) => set(() => d.archived = v),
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
              d.name = name.text.trim();
              final step = num.tryParse(increment.text);
              if (step == null || !step.isFinite || step <= 0 || step > 100) {
                throw const FormatException(
                  'Weight step must be between 0 and 100 kg.',
                );
              }
              d.increment = toMg(step, 'kg');
              await store.saveDefinition(d);
              if (c.mounted) Navigator.pop(c);
            }),
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
}

Future<void> editMembership(
  BuildContext context,
  LogStore store,
  Profile p, {
  Membership? membership,
}) async {
  final m = membership == null
      ? Membership(profileId: p.id, gym: '', joined: today(), due: today())
      : Membership.fromJson(cloneJson(membership.toJson()));
  final gym = TextEditingController(text: m.gym),
      fee = TextEditingController(text: number(m.fee / 100)),
      currency = TextEditingController(text: m.currency),
      custom = TextEditingController(text: '${m.customDays}');
  await showDialog<void>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: const Text('Gym membership'),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: gym,
                  decoration: const InputDecoration(labelText: 'Gym name'),
                  maxLength: 100,
                ),
                TextField(
                  controller: fee,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Fee'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: currency,
                  decoration: const InputDecoration(
                    labelText: 'Currency code (e.g. PKR, USD)',
                  ),
                  maxLength: 3,
                ),
                DropdownButtonFormField<int>(
                  initialValue: m.months,
                  decoration: const InputDecoration(labelText: 'Billing cycle'),
                  items: const [
                    DropdownMenuItem(value: 1, child: Text('Monthly')),
                    DropdownMenuItem(value: 3, child: Text('Quarterly')),
                    DropdownMenuItem(value: 6, child: Text('Half-yearly')),
                    DropdownMenuItem(value: 12, child: Text('Yearly')),
                    DropdownMenuItem(value: 0, child: Text('Custom days')),
                  ],
                  onChanged: (v) => set(() => m.months = v!),
                ),
                if (m.months == 0)
                  TextField(
                    controller: custom,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Days per cycle',
                    ),
                  ),
                ListTile(
                  title: const Text('Joined'),
                  subtitle: Text(m.joined),
                  trailing: const Icon(Icons.calendar_month),
                  onTap: () async {
                    final date = await chooseDate(c, initial: m.joined);
                    if (date != null) set(() => m.joined = date);
                  },
                ),
                ListTile(
                  title: const Text('Next due'),
                  subtitle: Text(m.due),
                  trailing: const Icon(Icons.calendar_month),
                  onTap: () async {
                    final date = await chooseDate(c, initial: m.due);
                    if (date != null) {
                      set(() {
                        m.due = date;
                        m.anchor = DateTime.parse(date).day;
                      });
                    }
                  },
                ),
                if (membership != null)
                  SwitchListTile(
                    title: const Text('Archive membership'),
                    value: m.archived,
                    onChanged: (v) => set(() => m.archived = v),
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
              final f = num.tryParse(fee.text);
              final days = int.tryParse(custom.text);
              if (gym.text.trim().isEmpty ||
                  f == null ||
                  !f.isFinite ||
                  f < 0 ||
                  f > 100000000 ||
                  days == null ||
                  days < 1 ||
                  days > 3650 ||
                  !RegExp(
                    r'^[A-Z]{3}$',
                  ).hasMatch(currency.text.toUpperCase())) {
                throw const FormatException(
                  'Check gym, fee, currency and billing days.',
                );
              }
              m.gym = gym.text.trim();
              m.fee = (f * 100).round();
              m.currency = currency.text.toUpperCase();
              m.customDays = days;
              await store.saveMembership(m);
              if (c.mounted) Navigator.pop(c);
            }),
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
}
