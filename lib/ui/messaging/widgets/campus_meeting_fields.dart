import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class CampusMeetingFields extends StatelessWidget {
  const CampusMeetingFields({
    super.key,
    required this.note,
    required this.time,
    required this.enabled,
    required this.onTime,
    required this.onChange,
  });
  final TextEditingController note;
  final DateTime? time;
  final bool enabled;
  final ValueChanged<DateTime?> onTime;
  final VoidCallback onChange;

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: now.add(const Duration(days: 30)),
      initialDate: time ?? now,
    );
    if (!context.mounted || day == null) return;
    final clock = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(
        time ?? now.add(const Duration(hours: 1)),
      ),
    );
    if (!context.mounted || clock == null) return;
    final value = DateTime(
      day.year,
      day.month,
      day.day,
      clock.hour,
      clock.minute,
    );
    if (!value.isAfter(DateTime.now())) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Choose a future time.')));
      return;
    }
    onTime(value);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: note,
          enabled: enabled,
          maxLength: 240,
          maxLines: 3,
          minLines: 1,
          onChanged: (_) => onChange(),
          decoration: const InputDecoration(
            labelText: 'Add a note (optional)',
            prefixIcon: Icon(Icons.notes_rounded),
          ),
        ),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: enabled ? () => _pick(context) : null,
              icon: const Icon(Icons.schedule),
              label: Text(
                time == null
                    ? 'Add a time'
                    : DateFormat.MMMd().add_jm().format(time!),
              ),
            ),
            if (time != null)
              TextButton(
                onPressed: enabled ? () => onTime(null) : null,
                child: const Text('Clear time'),
              ),
          ],
        ),
      ],
    ),
  );
}
