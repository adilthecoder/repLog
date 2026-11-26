import 'dart:convert';
import 'package:flutter/material.dart';
import '../domain/models.dart';

void message(BuildContext context, String text) {
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }
}

Future<void> guard(BuildContext context, Future<void> Function() action) async {
  try {
    await action();
  } catch (e) {
    if (context.mounted) {
      message(context, e is FormatException ? e.message : e.toString());
    }
  }
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String text, {
  String action = 'Confirm',
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;
Future<String?> ask(
  BuildContext context,
  String title, {
  String initial = '',
  bool secret = false,
  String? hint,
  TextInputType? keyboardType,
}) async {
  final controller = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        obscureText: secret,
        keyboardType: keyboardType,
        maxLength: secret ? 200 : 1000,
        decoration: InputDecoration(hintText: hint),
        onSubmitted: (v) => Navigator.pop(c, v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(c, controller.text),
          child: const Text('Continue'),
        ),
      ],
    ),
  );
}

Future<String?> chooseDate(BuildContext context, {String? initial}) async {
  final d = await showDatePicker(
    context: context,
    initialDate: DateTime.parse(initial ?? today()),
    firstDate: DateTime(1900),
    lastDate: DateTime(2200, 12, 31),
  );
  return d == null ? null : dateKey(d);
}

Widget titleBlock(String eyebrow, String title, String detail) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 16),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        eyebrow.toUpperCase(),
        style: const TextStyle(
          color: Color(0xFFB9F36B),
          fontSize: 12,
          letterSpacing: 2,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 8),
      Text(
        title,
        style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 6),
      Text(detail, style: const TextStyle(color: Color(0xFFA7B2AA))),
    ],
  ),
);
Widget empty(
  String title,
  String detail, {
  IconData icon = Icons.fitness_center,
}) => Padding(
  padding: const EdgeInsets.all(24),
  child: Column(
    children: [
      Icon(icon, size: 44, color: const Color(0xFFB9F36B)),
      const SizedBox(height: 16),
      Text(
        title,
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 8),
      Text(detail, textAlign: TextAlign.center),
    ],
  ),
);
Widget thumbnail(Definition? d) => ClipRRect(
  borderRadius: BorderRadius.circular(12),
  child: d?.image != null
      ? Image.memory(
          base64Decode(d!.image!),
          width: 48,
          height: 48,
          fit: BoxFit.cover,
          errorBuilder: (c, e, s) => const Icon(Icons.fitness_center),
        )
      : Container(
          width: 48,
          height: 48,
          color: const Color(0xFF354032),
          child: Icon(
            d?.measurement == 'Duration'
                ? Icons.timer_outlined
                : usesDistance(d?.measurement ?? '')
                ? Icons.directions_run
                : Icons.fitness_center,
            color: const Color(0xFFB9F36B),
          ),
        ),
);
Widget statusChip(String status) => Chip(
  label: Text(status),
  visualDensity: VisualDensity.compact,
  side: BorderSide.none,
  backgroundColor: status == 'completed'
      ? const Color(0xFF385522)
      : const Color(0xFF303B34),
);

class StepValue extends StatelessWidget {
  final String label;
  final num value, step;
  final ValueChanged<num> onChanged;
  final bool integer;
  const StepValue({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.step = 1,
    this.integer = false,
  });
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(fontSize: 11, color: Color(0xFFB9C2BA)),
      ),
      Row(
        children: [
          IconButton(
            tooltip: 'Decrease $label',
            onPressed: () => onChanged((value - step).clamp(0, 1000000)),
            icon: const Icon(Icons.remove_circle_outline),
          ),
          Expanded(
            child: InkWell(
              onTap: () async {
                final result = await ask(
                  context,
                  label,
                  initial: number(value),
                  keyboardType: TextInputType.numberWithOptions(
                    decimal: !integer,
                  ),
                );
                if (result == null) return;
                final n = num.tryParse(result);
                if (n == null ||
                    !n.isFinite ||
                    n < 0 ||
                    (integer && n != n.round())) {
                  if (context.mounted) {
                    message(
                      context,
                      'Enter a valid non-negative ${integer ? 'whole ' : ''}number.',
                    );
                  }
                  return;
                }
                onChanged(n);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text(
                  number(value),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Increase $label',
            onPressed: () => onChanged(value + step),
            icon: const Icon(Icons.add_circle_outline),
          ),
        ],
      ),
    ],
  );
}
