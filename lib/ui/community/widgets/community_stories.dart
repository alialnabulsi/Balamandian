import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../data/repositories/community_repository.dart';
import '../../../domain/models/community.dart';
import '../../../domain/models/profile_models.dart';
import '../../core/ui/avatars/profile_avatar.dart';
import '../../core/ui/navigation/app_motion.dart';
import 'community_actions.dart';
import 'community_author.dart';
import 'community_media.dart';
import 'community_story_viewer.dart';

export 'community_story_viewer.dart' show CommunityStoryViewer;

Future<void> _presentStory(BuildContext context, CommunityStoryViewer viewer) {
  final reduced = reduceAppMotion(context);
  return Navigator.of(context, rootNavigator: true).push<void>(
    PageRouteBuilder<void>(
      fullscreenDialog: true,
      allowSnapshotting: false,
      transitionDuration: reduced
          ? Duration.zero
          : const Duration(milliseconds: 180),
      reverseTransitionDuration: reduced
          ? Duration.zero
          : const Duration(milliseconds: 150),
      pageBuilder: (_, _, _) => viewer,
      transitionsBuilder: (_, animation, _, child) => FadeTransition(
        opacity: animation.drive(CurveTween(curve: Curves.easeOutCubic)),
        child: child,
      ),
    ),
  );
}

class CommunityProfileStories extends StatefulWidget {
  const CommunityProfileStories({
    super.key,
    required this.repository,
    required this.author,
    required this.loadAvatar,
    required this.size,
    this.onEdit,
  });
  final CommunityRepository repository;
  final PublicUserIdentity author;
  final CommunityAvatarLoader loadAvatar;
  final double size;
  final VoidCallback? onEdit;
  @override
  State<CommunityProfileStories> createState() =>
      _CommunityProfileStoriesState();
}

class _CommunityProfileStoriesState extends State<CommunityProfileStories> {
  late Future<List<CommunityEntry>> _stories;
  @override
  void initState() {
    super.initState();
    _load();
    widget.repository.addListener(_reload);
  }

  void _load() {
    _stories = widget.repository.stories(author: widget.author.id);
  }

  void _reload() {
    if (mounted) setState(_load);
  }

  @override
  void didUpdateWidget(covariant CommunityProfileStories oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repository != widget.repository) {
      oldWidget.repository.removeListener(_reload);
      widget.repository.addListener(_reload);
    }
    if (oldWidget.repository != widget.repository ||
        oldWidget.author.id != widget.author.id) {
      _load();
    }
  }

  @override
  void dispose() {
    widget.repository.removeListener(_reload);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<CommunityEntry>>(
    future: _stories,
    builder: (context, snapshot) {
      final active =
          (snapshot.connectionState == ConnectionState.done
                  ? snapshot.data
                  : null)
              ?.where(
                (entry) => entry.expiresAt?.isAfter(DateTime.now()) == true,
              )
              .toList() ??
          [];
      return ProfileAvatar(
        identity: widget.author,
        loadAvatar: widget.loadAvatar,
        size: widget.size,
        onEdit: widget.onEdit,
        showEditIndicator: false,
        storyUnseen: active.isEmpty ? null : active.any((entry) => !entry.seen),
        onStory: active.isEmpty
            ? null
            : () async {
                await _presentStory(
                  context,
                  CommunityStoryViewer(
                    repository: widget.repository,
                    entries: active,
                    loadAvatar: widget.loadAvatar,
                  ),
                );
                _reload();
              },
      );
    },
  );
}

class CommunityStories extends StatelessWidget {
  const CommunityStories({
    super.key,
    required this.entries,
    required this.repository,
    required this.loadAvatar,
    this.error,
    this.retry,
    this.onClosed,
  });
  final List<CommunityEntry> entries;
  final CommunityRepository repository;
  final CommunityAvatarLoader loadAvatar;
  final Object? error;
  final VoidCallback? retry;
  final Future<void> Function()? onClosed;

  Future<void> _open(
    BuildContext context,
    List<CommunityEntry> stories, {
    bool own = false,
    List<List<CommunityEntry>> following = const [],
  }) async {
    if (own) {
      if (stories.isEmpty) {
        await context.push<void>('/community/create/story');
        return;
      }
      final action = await communityMenu<String>(
        context,
        child: const CommunityMenuBody(
          title: 'Your story',
          children: [
            CommunityMenuOption(
              'View story',
              Icons.play_circle_outline,
              'view',
            ),
            CommunityMenuOption(
              'Add story',
              Icons.add_photo_alternate_outlined,
              'add',
            ),
          ],
        ),
      );
      if (!context.mounted || action == null) return;
      if (action == 'add') {
        await context.push<void>('/community/create/story');
        return;
      }
    }
    await _presentStory(
      context,
      CommunityStoryViewer(
        repository: repository,
        entries: stories,
        following: following,
        loadAvatar: loadAvatar,
      ),
    );
    if (context.mounted) await onClosed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final grouped = <String, List<CommunityEntry>>{};
    for (final entry in entries) {
      if (entry.expiresAt?.isAfter(DateTime.now()) == true) {
        grouped.putIfAbsent(entry.author.id, () => []).add(entry);
      }
    }
    final own = grouped.remove(repository.userId) ?? [];
    final groups = grouped.values.toList()
      ..sort((a, b) {
        final seen = a.every((v) => v.seen) == b.every((v) => v.seen)
            ? 0
            : a.every((v) => v.seen)
            ? 1
            : -1;
        return seen != 0
            ? seen
            : b.first.createdAt.compareTo(a.first.createdAt);
      });
    final fontScale = MediaQuery.textScalerOf(context).scale(12);
    return SizedBox(
      height: 112 + ((fontScale - 12) * 2).clamp(0, 32),
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: groups.length + (error == null ? 1 : 2),
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          if (index > groups.length) {
            return Center(
              child: IconButton(
                tooltip: 'Retry stories',
                onPressed: retry,
                icon: const Icon(Icons.refresh_rounded),
              ),
            );
          }
          final stories = index == 0 ? own : groups[index - 1];
          return StoryTile(
            repository: repository,
            entry: stories.firstOrNull,
            own: index == 0,
            unseen: stories.any((story) => !story.seen),
            onTap: () => _open(
              context,
              stories,
              own: index == 0,
              following: [
                ...groups.skip(index),
                if (index > 1) ...groups.take(index - 1),
              ],
            ),
          );
        },
      ),
    );
  }
}

class StoryTile extends StatelessWidget {
  const StoryTile({
    super.key,
    required this.repository,
    required this.entry,
    required this.own,
    required this.unseen,
    required this.onTap,
  });
  final CommunityRepository repository;
  final CommunityEntry? entry;

  final bool own, unseen;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final name = own ? 'Your story' : entry!.author.displayName;
    return Semantics(
      button: true,
      onTap: onTap,
      excludeSemantics: true,
      label: entry == null
          ? 'Add your story'
          : '$name, ${unseen ? 'unseen' : 'viewed'}',
      child: SizedBox(
        width: 86,
        child: Material(
          color: colors.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(24),
              topRight: Radius.circular(12),
              bottomLeft: Radius.circular(12),
              bottomRight: Radius.circular(18),
            ),
            side: BorderSide(
              color: unseen ? colors.tertiary : colors.outlineVariant,
              width: unseen ? 2 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (entry case final story?)
                CommunityMedia(
                  repository: repository,
                  image: story.media.first,
                  label: 'Story preview',
                ),
              if (entry != null)
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black38,
                        Colors.transparent,
                        Color(0xc9001021),
                      ],
                      stops: [0, .52, 1],
                    ),
                  ),
                ),
              if (entry == null)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 7),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(
                          radius: 15,
                          backgroundColor: colors.primary,
                          foregroundColor: colors.onPrimary,
                          child: const Icon(Icons.add_rounded, size: 20),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          name,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelMedium,
                        ),
                      ],
                    ),
                  ),
                ),
              if (entry != null)
                Positioned(
                  left: 9,
                  right: 8,
                  bottom: 10,
                  child: Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: Colors.white,
                    ),
                  ),
                ),
              Material(
                type: MaterialType.transparency,
                child: InkWell(onTap: onTap),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
