import 'package:flutter/material.dart';

import '../../core/ui/navigation/app_motion.dart';
import '../../community/widgets/community_actions.dart';
import '../view_models/messaging_inbox_model.dart';

class MessagingInboxTabs extends StatelessWidget {
  const MessagingInboxTabs({
    super.key,
    required this.controller,
    required this.onSelected,
  });

  final TabController controller;
  final ValueChanged<InboxSection> onSelected;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scrollable =
          constraints.maxWidth < 300 ||
          MediaQuery.textScalerOf(context).scale(12) > 14;
      return TabBar(
        controller: controller,
        isScrollable: scrollable,
        tabAlignment: scrollable ? TabAlignment.start : TabAlignment.fill,
        labelPadding: const EdgeInsets.symmetric(horizontal: 5),
        labelStyle: Theme.of(context).textTheme.labelMedium,
        onTap: (index) => onSelected(InboxSection.values[index]),
        tabs: [
          for (final section in InboxSection.values)
            Tab(child: Text(section.label, textAlign: TextAlign.center)),
        ],
      );
    },
  );
}

class MessagingInboxOptions extends StatelessWidget {
  const MessagingInboxOptions({
    super.key,
    required this.model,
    required this.onArchive,
  });

  final MessagingInboxModel model;
  final VoidCallback onArchive;

  @override
  Widget build(BuildContext context) {
    final filters = {
      'all': model.archived
          ? 'All archived conversations'
          : 'All conversations',
      'direct': 'Direct messages',
      'group': 'Private groups',
      if (model.archived) ...{
        'study': 'Study rooms',
        'channel': 'Official channels',
      },
    };
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        if (model.archived)
          Flexible(
            child: TextButton.icon(
              onPressed: onArchive,
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text('Inbox'),
            ),
          )
        else
          Flexible(
            child: TextButton.icon(
              onPressed: onArchive,
              icon: const Icon(Icons.archive_outlined, size: 18),
              label: const Text('Archive'),
            ),
          ),
        PopupMenuButton<String>(
          tooltip: 'Filter conversation type',
          popUpAnimationStyle: accessibleOverlayMotion(context),
          initialValue: model.kind ?? 'all',
          onSelected: (value) => model.filter(value == 'all' ? null : value),
          itemBuilder: (context) => [
            for (final entry in filters.entries)
              CheckedPopupMenuItem(
                value: entry.key,
                checked: entry.key == (model.kind ?? 'all'),
                child: Text(entry.value),
              ),
          ],
          icon: Icon(
            model.kind == null ? Icons.filter_list : Icons.filter_alt_rounded,
          ),
        ),
      ],
    );
  }
}

class MessagingCreateMenu extends StatelessWidget {
  const MessagingCreateMenu({super.key});

  @override
  Widget build(BuildContext context) => const CommunityMenuBody(
    title: 'Create',
    children: [
      CommunityMenuOption(
        'Create study room',
        Icons.menu_book_outlined,
        '/messages/study/new',
        subtitle: 'Open a space for a university course',
      ),
      CommunityMenuOption(
        'New message',
        Icons.chat_bubble_outline_rounded,
        '/messages/new',
        subtitle: 'Start a one-to-one conversation',
      ),
      CommunityMenuOption(
        'Create private group',
        Icons.group_add_outlined,
        '/messages/new-group',
        subtitle: 'Invite members to a private conversation',
      ),
    ],
  );
}
