import 'package:flutter/material.dart';

class VerificationMark extends StatelessWidget {
  const VerificationMark({super.key, this.size = 22});
  final double size;
  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'Identity verified through university SIS',
    child: Semantics(
      label: 'University verified',
      child: Icon(
        Icons.verified_rounded,
        size: size,
        color: Theme.of(context).colorScheme.primary,
      ),
    ),
  );
}

class InstitutionalBadge extends StatelessWidget {
  const InstitutionalBadge({super.key, required this.role});
  final String role;
  static String label(String role) => switch (role) {
    'verified' => 'SIS Verified',
    'student' => 'Student',
    'instructor' => 'Instructor',
    'advisor' => 'Advisor',
    'staff' => 'Staff',
    _ =>
      role
          .split('_')
          .map((p) => p.isEmpty ? p : '${p[0].toUpperCase()}${p.substring(1)}')
          .join(' '),
  };
  static IconData icon(String role) => switch (role) {
    'verified' => Icons.verified_rounded,
    'student' => Icons.school_outlined,
    'instructor' => Icons.co_present_outlined,
    'advisor' => Icons.forum_outlined,
    'staff' => Icons.badge_outlined,
    _ => Icons.account_balance_outlined,
  };

  static String description(String role) => switch (role) {
    'verified' => 'University identity verified through SIS.',
    'student' => 'Registered student at the University of Balamand.',
    'instructor' => 'Teaching staff at the University of Balamand.',
    'advisor' => 'Academic advisor at the University of Balamand.',
    'staff' => 'Staff member at the University of Balamand.',
    _ => 'Institutional role supplied by the University of Balamand.',
  };

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: role == 'verified' ? 'Verified' : label(role),
    color: Theme.of(context).colorScheme.primary,
    iconSize: 17,
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints.tightFor(width: 34, height: 44),
    style: IconButton.styleFrom(
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    icon: Icon(icon(role)),
    onPressed: () => showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        top: false,
        child: ListTile(
          contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          leading: Icon(icon(role)),
          title: Text(role == 'verified' ? 'Verified' : label(role)),
          subtitle: Text(description(role)),
        ),
      ),
    ),
  );
}
