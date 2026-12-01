import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/models/task_models.dart';
import 'task_kanban_card.dart';
import 'task_kanban_column.dart';

class TaskKanbanBoard extends StatefulWidget {
  const TaskKanbanBoard({
    super.key,
    required this.tasks,
    required this.enabled,
    required this.onEdit,
    required this.onDelete,
    required this.onStatus,
    this.pendingId,
  });

  final List<PlannerTask> tasks;
  final bool enabled;
  final String? pendingId;
  final ValueChanged<PlannerTask> onEdit, onDelete;
  final void Function(PlannerTask, TaskStatus) onStatus;

  @override
  State<TaskKanbanBoard> createState() => _TaskKanbanBoardState();
}

class _TaskKanbanBoardState extends State<TaskKanbanBoard> {
  PlannerTask? _dragged;

  void _endDrag() {
    if (_dragged != null && mounted) setState(() => _dragged = null);
  }

  @override
  void didUpdateWidget(covariant TaskKanbanBoard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled || !identical(oldWidget.tasks, widget.tasks)) {
      _endDrag();
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const gap = 6.0;
      final cardWidth = (constraints.maxWidth - gap * 2) / 3;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final status in TaskStatus.values) ...[
            if (status != TaskStatus.todo) const SizedBox(width: gap),
            Expanded(
              child: TaskKanbanColumn(
                key: ValueKey('column-${status.value}'),
                status: status,
                tasks: widget.tasks
                    .where((task) => task.status == status)
                    .toList(),
                enabled: widget.enabled,
                pendingId: widget.pendingId,
                onAccept: (task) {
                  if (task.status != status) widget.onStatus(task, status);
                  _endDrag();
                },
                cardBuilder: (task) => LongPressDraggable<PlannerTask>(
                  key: ValueKey('drag-${task.id}'),
                  data: task,
                  maxSimultaneousDrags:
                      widget.enabled &&
                          (_dragged == null || identical(_dragged, task))
                      ? 1
                      : 0,
                  hapticFeedbackOnStart: false,
                  onDragStarted: () {
                    setState(() => _dragged = task);
                    unawaited(HapticFeedback.lightImpact());
                  },
                  onDragEnd: (_) => _endDrag(),
                  feedback: SizedBox(
                    width: cardWidth,
                    child: TaskKanbanCard(task: task, lifted: true),
                  ),
                  childWhenDragging: Opacity(
                    opacity: .35,
                    child: TaskKanbanCard(task: task),
                  ),
                  child: TaskKanbanCard(
                    task: task,
                    pending: widget.pendingId == task.id,
                    onEdit: widget.enabled ? () => widget.onEdit(task) : null,
                  ),
                ),
              ),
            ),
          ],
        ],
      );
    },
  );
}
