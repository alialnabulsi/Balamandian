import 'package:flutter/material.dart';

import '../../../domain/models/task_models.dart';
import '../../core/themes/app_tokens.dart';

class TaskKanbanCard extends StatelessWidget {
  const TaskKanbanCard({
    super.key,
    required this.task,
    this.onEdit,
    this.pending = false,
    this.lifted = false,
  });
  final PlannerTask task;
  final VoidCallback? onEdit;
  final bool pending, lifted;
  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    elevation: lifted ? 8 : 1,
    borderRadius: BorderRadius.circular(AppTokens.controlRadius),
    child: InkWell(
      borderRadius: BorderRadius.circular(AppTokens.controlRadius),
      onTap: onEdit,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              task.title,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                decoration: task.status == TaskStatus.done
                    ? TextDecoration.lineThrough
                    : null,
              ),
            ),
            if (pending)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: LinearProgressIndicator(semanticsLabel: 'Saving task'),
              ),
          ],
        ),
      ),
    ),
  );
}
