import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:intl/intl.dart';

import '../../../data/repositories/community_repository.dart';
import '../../../domain/models/community.dart';
import '../../core/ui/avatars/member_avatar.dart';
import 'community_author.dart';
import 'community_media.dart';

class CommunityStoryFrame extends StatelessWidget {
  const CommunityStoryFrame({
    super.key,
    required this.story,
    required this.repository,
    required this.onHold,
    required this.onStep,
    required this.onReady,
  });

  final CommunityEntry story;
  final CommunityRepository repository;
  final ValueChanged<bool> onHold;
  final ValueChanged<int> onStep;
  final VoidCallback onReady;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, viewport) => Semantics(
      customSemanticsActions: {
        const CustomSemanticsAction(label: 'Previous story'): () => onStep(-1),
        const CustomSemanticsAction(label: 'Next story'): () => onStep(1),
      },
      child: GestureDetector(
        excludeFromSemantics: true,
        behavior: HitTestBehavior.opaque,
        onTapUp: (tap) =>
            onStep(tap.localPosition.dx < viewport.maxWidth / 2 ? -1 : 1),
        onLongPressStart: (_) => onHold(true),
        onLongPressEnd: (_) => onHold(false),
        onLongPressCancel: () => onHold(false),
        onHorizontalDragEnd: (drag) {
          final speed = drag.primaryVelocity ?? 0;
          if (speed != 0) onStep(speed < 0 ? 1 : -1);
        },
        child: CommunityMedia(
          key: ValueKey(story.id),
          repository: repository,
          image: story.media.first,
          fit: BoxFit.contain,
          full: true,
          fadeWhenReady: true,
          label: 'Story by ${story.author.displayName}',
          onReady: onReady,
        ),
      ),
    ),
  );
}

class StoryViewerHeader extends StatelessWidget {
  const StoryViewerHeader({
    super.key,
    required this.progress,
    required this.index,
    required this.total,
    required this.story,
    required this.loadAvatar,
    this.onOptions,
    required this.onClose,
  });

  final Animation<double> progress;
  final int index, total;
  final CommunityEntry? story;
  final CommunityAvatarLoader loadAvatar;
  final VoidCallback? onOptions;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.black87, Color(0xb3000000), Colors.transparent],
        stops: [0, .65, 1],
      ),
    ),
    child: SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedBuilder(
              animation: progress,
              builder: (context, _) => Row(
                spacing: 4,
                children: [
                  for (var i = 0; i < total; i++)
                    Expanded(
                      child: LinearProgressIndicator(
                        minHeight: 3,
                        borderRadius: BorderRadius.circular(8),
                        value: i < index
                            ? 1
                            : i == index
                            ? progress.value
                            : 0,
                        color: Colors.white,
                        backgroundColor: Colors.white38,
                        semanticsLabel: i == index
                            ? 'Story ${i + 1} of $total'
                            : null,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                if (story case final current?) ...[
                  MemberAvatar(
                    identity: current.author,
                    loadAvatar: loadAvatar,
                    size: 36,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          current.author.displayName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          DateFormat.MMMd().add_jm().format(
                            current.createdAt.toLocal(),
                          ),
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                ] else
                  const Spacer(),
                if (onOptions != null)
                  IconButton(
                    tooltip: 'Story options',
                    color: Colors.white,
                    onPressed: onOptions,
                    icon: const Icon(Icons.more_horiz_rounded),
                  ),
                IconButton(
                  tooltip: 'Close story',
                  color: Colors.white,
                  onPressed: onClose,
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class StoryViewerFooter extends StatelessWidget {
  const StoryViewerFooter({
    super.key,
    required this.caption,
    required this.actions,
  });

  final String caption;
  final Widget actions;

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x55000000), Colors.black87],
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 16, 14, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (caption.isNotEmpty && keyboard == 0)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                    child: Text(
                      caption,
                      maxLines: 5,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Colors.white,
                        shadows: const [
                          Shadow(color: Colors.black87, blurRadius: 8),
                        ],
                      ),
                    ),
                  ),
                actions,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
