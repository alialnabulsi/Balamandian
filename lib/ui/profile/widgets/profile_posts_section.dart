import 'package:flutter/material.dart';

import '../../core/ui/illustrations/campus_line_art.dart';

/// Community can supply a real grid/count without changing the profile layout.
class ProfilePostsSection extends StatefulWidget {
  const ProfilePostsSection({
    super.key,
    this.grid,
    this.gridBuilder,
    this.count = 0,
    this.isSelf = true,
  });
  final Widget? grid;
  final Widget Function(String collection)? gridBuilder;
  final int count;
  final bool isSelf;
  @override
  State<ProfilePostsSection> createState() => _ProfilePostsSectionState();
}

class _ProfilePostsSectionState extends State<ProfilePostsSection> {
  String _collection = 'posts';

  @override
  void didUpdateWidget(ProfilePostsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.isSelf) _collection = 'posts';
  }

  @override
  Widget build(BuildContext context) {
    final sections = widget.isSelf && widget.gridBuilder != null
        ? const ['Posts', 'Saved', 'Archive']
        : const ['Posts'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DefaultTabController(
          length: sections.length,
          child: TabBar(
            onTap: (index) =>
                setState(() => _collection = sections[index].toLowerCase()),
            tabs: [for (final section in sections) Tab(text: section)],
          ),
        ),
        const SizedBox(height: 6),
        if (widget.gridBuilder != null)
          widget.gridBuilder!(_collection)
        else if (widget.grid != null)
          widget.grid!
        else
          const ProfilePostsEmptyState(),
      ],
    );
  }
}

class ProfilePostsEmptyState extends StatelessWidget {
  const ProfilePostsEmptyState({super.key});
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      child: Column(
        children: [
          CampusLineArt(
            color: theme.brightness == Brightness.dark
                ? theme.colorScheme.primary
                : null,
          ),
          const SizedBox(height: 8),
          Text(
            'No posts yet',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Campus posts are coming soon.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
