import 'package:flutter/material.dart';

import '../../core/themes/app_tokens.dart';

/// Deliberately contains no phone number, gesture or dialing callback.
class CampusContactItem extends StatelessWidget {
  const CampusContactItem({super.key, required this.label, required this.icon});
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
    child: Row(
      children: [
        Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: AppTokens.space * 1.5),
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.titleSmall),
        ),
      ],
    ),
  );
}

class CampusContactsPanel extends StatelessWidget {
  const CampusContactsPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const contacts = [
      CampusContactItem(label: 'Campus Security', icon: Icons.shield_outlined),
      CampusContactItem(
        label: 'Campus Medical Support',
        icon: Icons.medical_services_outlined,
      ),
      CampusContactItem(
        label: 'Student Affairs',
        icon: Icons.people_outline_rounded,
      ),
      CampusContactItem(
        label: 'IT Helpdesk',
        icon: Icons.support_agent_rounded,
      ),
    ];
    return Material(
      color: theme.colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.controlRadius),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
            child: Text(
              'Verified contact details are unavailable.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          for (final (index, contact) in contacts.indexed) ...[
            if (index > 0) const Divider(height: 1, indent: 14, endIndent: 14),
            contact,
          ],
        ],
      ),
    );
  }
}
