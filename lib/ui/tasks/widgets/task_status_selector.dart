import 'package:flutter/material.dart';

import '../../../domain/models/task_models.dart';

class TaskStatusSelector extends StatelessWidget {
  const TaskStatusSelector({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final TaskStatus value;
  final ValueChanged<TaskStatus>? onChanged;

  @override
  Widget build(BuildContext context) => InputDecorator(
    decoration: const InputDecoration(labelText: 'Status'),
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final status in TaskStatus.values)
          ChoiceChip(
            label: Text(status.label),
            selected: value == status,
            onSelected: onChanged == null ? null : (_) => onChanged!(status),
          ),
      ],
    ),
  );
}
