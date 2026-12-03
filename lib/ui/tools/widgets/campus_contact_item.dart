import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/themes/app_tokens.dart';

class CampusContactItem extends StatelessWidget {
  const CampusContactItem({
    super.key,
    required this.label,
    required this.icon,
    required this.detail,
    required this.onOpen,
    this.phone,
    this.copyValue,
    this.email,
    this.source,
    this.website,
  });

  final String label, detail;
  final IconData icon;
  final String? phone, copyValue, email, source, website;
  final ValueChanged<Uri> onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final value = copyValue ?? phone ?? email;
    return ListTile(
      leading: Icon(icon, color: theme.colorScheme.primary),
      title: Text(label, style: theme.textTheme.titleSmall),
      subtitle: Text(detail),
      trailing:
          phone == null && email == null && value == null && source == null
          ? const Icon(Icons.open_in_new_rounded, size: 20)
          : PopupMenuButton<String>(
              tooltip: 'Actions for $label',
              onSelected: (action) async {
                switch (action) {
                  case 'phone':
                    onOpen(Uri(scheme: 'tel', path: phone));
                  case 'email':
                    onOpen(Uri(scheme: 'mailto', path: email));
                  case 'copy':
                    await Clipboard.setData(ClipboardData(text: value!));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Contact copied')),
                      );
                    }
                  case 'source':
                    onOpen(Uri.parse(source!));
                }
              },
              itemBuilder: (_) => [
                if (phone != null)
                  const PopupMenuItem(
                    value: 'phone',
                    child: Text('Open phone dialer'),
                  ),
                if (email != null)
                  const PopupMenuItem(
                    value: 'email',
                    child: Text('Open email app'),
                  ),
                if (value != null)
                  const PopupMenuItem(
                    value: 'copy',
                    child: Text('Copy contact'),
                  ),
                if (source != null)
                  const PopupMenuItem(
                    value: 'source',
                    child: Text('View source'),
                  ),
              ],
            ),
      onTap: phone == null && email == null
          ? (website == null ? null : () => onOpen(Uri.parse(website!)))
          : () => onOpen(
              Uri(
                scheme: phone != null ? 'tel' : 'mailto',
                path: phone ?? email,
              ),
            ),
    );
  }
}

class CampusContactsPanel extends StatelessWidget {
  const CampusContactsPanel({super.key, required this.onOpen});
  final ValueChanged<Uri> onOpen;

  static const _directory =
      'https://www.balamand.edu.lb/ContactUs/Pages/ContactUs.aspx';

  @override
  Widget build(BuildContext context) => Column(
    spacing: AppTokens.space * 1.5,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _ContactGroup(
        title: 'Emergency assistance',
        urgent: true,
        contacts: [
          CampusContactItem(
            label: 'Lebanese Red Cross ambulance',
            icon: Icons.emergency_outlined,
            detail: '140 · Lebanon',
            phone: '140',
            source: 'https://help.unhcr.org/lebanon/en/emergency/',
            onOpen: onOpen,
          ),
          CampusContactItem(
            label: 'Campus Security',
            icon: Icons.shield_outlined,
            detail: '3411 · Internal university extension',
            copyValue: '3411',
            source: 'https://awareness.balamand.edu.lb/index.html',
            onOpen: onOpen,
          ),
          CampusContactItem(
            label: 'University Health Center',
            icon: Icons.medical_services_outlined,
            detail: '7777 · Internal extension\nSaliba Building, ground floor',
            copyValue: '7777',
            source: 'https://www.balamand.edu.lb/CurrentStudents/StudentServices/Pages/UniversityHealthCentre.aspx',
            onOpen: onOpen,
          ),
        ],
      ),
      _ContactGroup(
        title: 'University directory',
        contacts: [
          CampusContactItem(
            label: 'University switchboard · Al Koura',
            icon: Icons.account_balance_outlined,
            detail: '+961 6 930 250\ninfo@balamand.edu.lb',
            phone: '+9616930250',
            email: 'info@balamand.edu.lb',
            source: _directory,
            onOpen: onOpen,
          ),
          CampusContactItem(
            label: 'Student Affairs',
            icon: Icons.people_outline_rounded,
            detail: 'osa@balamand.edu.lb',
            email: 'osa@balamand.edu.lb',
            source: 'https://balamand.edu.lb/CurrentStudents/Pages/Home.aspx',
            onOpen: onOpen,
          ),
          CampusContactItem(
            label: 'IT Helpdesk',
            icon: Icons.support_agent_rounded,
            detail: 'University support portal',
            website: 'https://ithelpdesk.balamand.edu.lb/',
            onOpen: onOpen,
          ),
        ],
      ),
    ],
  );
}

class _ContactGroup extends StatelessWidget {
  const _ContactGroup({
    required this.title,
    required this.contacts,
    this.urgent = false,
  });
  final String title;
  final List<CampusContactItem> contacts;
  final bool urgent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      color: urgent
          ? theme.colorScheme.errorContainer.withValues(alpha: .24)
          : theme.colorScheme.surfaceContainerLow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Semantics(
              header: true,
              child: Text(title, style: theme.textTheme.titleSmall),
            ),
          ),
          for (final (index, contact) in contacts.indexed) ...[
            if (index > 0) const Divider(height: 1, indent: 16, endIndent: 16),
            contact,
          ],
        ],
      ),
    );
  }
}
