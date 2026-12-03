import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/ui/loading/inline_progress.dart';
import '../../../data/repositories/community_repository.dart';
import '../../../domain/models/community.dart';
import '../../../domain/models/profile_models.dart';
import '../../core/ui/avatars/member_avatar.dart';
import 'community_author.dart';

class StoryViewers extends StatefulWidget {
  const StoryViewers({
    super.key,
    required this.repository,
    required this.story,
    required this.loadAvatar,
  });
  final CommunityRepository repository;
  final CommunityEntry story;
  final CommunityAvatarLoader loadAvatar;
  @override
  State<StoryViewers> createState() => _StoryViewersState();
}

class _StoryViewersState extends State<StoryViewers> {
  final _items = <String, CommunityJson>{};
  String? _next;
  bool _busy = false, _failed = false;
  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      do {
        final page = await widget.repository.page(
          'stories/${widget.story.id}/viewers',
          (value) => value,
          cursor: _next,
        );
        if (!mounted) return;
        setState(() {
          for (final row in page.items) {
            _items[row['id'] as String] = row;
          }
          _next = page.next;
        });
      } while (_next != null);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entries = _items.values.toList(growable: false);
    final count = _busy || _failed ? null : entries.length;
    return SafeArea(
      top: false,
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .55,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Text(
                count == null ? 'Story viewers' : 'Story viewers ($count)',
                style: theme.textTheme.titleLarge,
              ),
            ),
            if (_busy) const InlineProgress('Loading story viewers…'),
            if (_failed)
              TextButton(onPressed: _load, child: const Text('Retry viewers')),
            if (count == 0) const ListTile(title: Text('No viewers yet')),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.only(bottom: 12),
                itemCount: entries.length,
                itemBuilder: (context, index) => StoryViewerRow(
                  data: entries[index],
                  loadAvatar: widget.loadAvatar,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class StoryViewerRow extends StatelessWidget {
  const StoryViewerRow({
    super.key,
    required this.data,
    required this.loadAvatar,
  });

  final CommunityJson data;
  final CommunityAvatarLoader loadAvatar;

  @override
  Widget build(BuildContext context) {
    final member = PublicUserIdentity.fromJson(data['member']);
    final seenAt = DateTime.tryParse(data['seenAt'] as String? ?? '');
    return ListTile(
      onTap: () => context.push('/members/${member.id}'),
      leading: MemberAvatar(identity: member, loadAvatar: loadAvatar, size: 40),
      title: Text(member.displayName),
      subtitle: seenAt == null
          ? null
          : Text(DateFormat.MMMd().add_jm().format(seenAt.toLocal())),
      trailing: data['liked'] == true
          ? Icon(
              Icons.favorite_rounded,
              color: Theme.of(context).colorScheme.error,
              semanticLabel: 'Liked your story',
              size: 19,
            )
          : null,
    );
  }
}
