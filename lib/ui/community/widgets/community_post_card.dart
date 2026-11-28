import 'dart:async';

import 'package:flutter/material.dart';

import 'package:intl/intl.dart';

import '../../../data/repositories/community_repository.dart';
import '../../../domain/models/community.dart';

import 'community_author.dart';
import 'community_gallery.dart';
import 'community_reaction_icon.dart';

export 'community_gallery.dart' show CommunityGallery;

class CommunityPostCard extends StatelessWidget {
  const CommunityPostCard({
    super.key,
    required this.post,
    required this.repository,
    required this.loadAvatar,
    required this.like,
    required this.ensureLike,
    required this.save,
    required this.comment,
    required this.menu,
    required this.share,
    this.onExpose,
    this.onReturn,
    this.detail = false,
    this.initialPhoto = 0,
    this.likeBusy = false,
    this.saveBusy = false,
  });
  final CommunityEntry post;
  final CommunityRepository repository;
  final CommunityAvatarLoader loadAvatar;
  final VoidCallback like, ensureLike, save, comment, menu, share;
  final VoidCallback? onExpose, onReturn;
  final bool detail, likeBusy, saveBusy;
  final int initialPhoto;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return CommunityExposure(
      onExpose: onExpose,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 2, 8, 2),
            child: Row(
              children: [
                Expanded(
                  child: CommunityAuthor(
                    author: post.author,
                    loadAvatar: loadAvatar,
                    size: 36,
                    showUsername: false,
                  ),
                ),
                IconButton(
                  tooltip: 'Post options',
                  onPressed: menu,
                  icon: const Icon(Icons.more_horiz_rounded),
                ),
              ],
            ),
          ),
          if (post.media.isNotEmpty)
            CommunityGallery(
              post: post,
              repository: repository,
              detail: detail,
              initialPhoto: initialPhoto,
              onReturn: onReturn,
              like: post.archived || !post.canLike ? null : ensureLike,
            ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      CommunityPostAction(
                        label: post.liked ? 'Unlike post' : 'Like post',
                        icon: post.liked
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: post.liked ? scheme.error : null,
                        onPressed:
                            likeBusy ||
                                post.archived ||
                                (!post.canLike && !post.liked)
                            ? null
                            : like,
                        count: post.likeCount,
                        animate: true,
                      ),
                      CommunityPostAction(
                        label: 'Comments',
                        onPressed: comment,
                        icon: Icons.chat_bubble_outline_rounded,
                        count: post.commentCount,
                      ),
                      IconButton(
                        tooltip: 'Share post',
                        onPressed: post.archived ? null : share,
                        icon: const Icon(Icons.send_outlined, size: 22),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: post.saved ? 'Remove from saved' : 'Save post',
                  onPressed: saveBusy || post.archived ? null : save,
                  icon: CommunityReactionIcon(
                    icon: post.saved
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    color: post.saved ? scheme.primary : null,
                  ),
                ),
              ],
            ),
          ),
          if (post.caption.isNotEmpty)
            CommunityCaption(text: post.caption, expanded: detail),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Text(
              DateFormat.yMMMd().format(post.createdAt.toLocal()),
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          Divider(height: 1, color: scheme.outlineVariant),
        ],
      ),
    );
  }
}

class CommunityPostAction extends StatelessWidget {
  const CommunityPostAction({
    super.key,
    required this.label,
    required this.icon,
    required this.count,
    this.color,
    this.size = 23,
    this.onPressed,
    this.animate = false,
  });

  final String label;
  final IconData icon;
  final int count;
  final Color? color;
  final double size;
  final VoidCallback? onPressed;
  final bool animate;

  @override
  Widget build(BuildContext context) => Semantics(
    label: count == 0 ? label : '$label, $count',
    button: true,
    enabled: onPressed != null,
    onTap: onPressed,
    excludeSemantics: true,
    child: IconButton(
      tooltip: label,
      onPressed: onPressed,
      color: color,
      icon: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (animate)
            CommunityReactionIcon(icon: icon, size: size, color: color)
          else
            Icon(icon, size: size),
          if (count > 0) ...[
            const SizedBox(width: 5),
            Text(
              NumberFormat.compact().format(count),
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: color),
            ),
          ],
        ],
      ),
    ),
  );
}

class CommunityCaption extends StatefulWidget {
  const CommunityCaption({
    super.key,
    required this.text,
    required this.expanded,
  });

  final String text;
  final bool expanded;

  @override
  State<CommunityCaption> createState() => _CommunityCaptionState();
}

class _CommunityCaptionState extends State<CommunityCaption> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final measurer = TextPainter(
            text: TextSpan(text: widget.text, style: style),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
            maxLines: 3,
          )..layout(maxWidth: constraints.maxWidth);
          final canExpand = !widget.expanded && measurer.didExceedMaxLines;
          measurer.dispose();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.text,
                style: style,
                maxLines: canExpand && !_showAll ? 3 : null,
                overflow: canExpand && !_showAll ? TextOverflow.ellipsis : null,
              ),
              if (canExpand)
                TextButton(
                  onPressed: () => setState(() => _showAll = !_showAll),
                  child: Text(_showAll ? 'Show less' : 'Read more'),
                ),
            ],
          );
        },
      ),
    );
  }
}

class CommunityExposure extends StatefulWidget {
  const CommunityExposure({super.key, required this.child, this.onExpose});
  final Widget child;
  final VoidCallback? onExpose;
  @override
  State<CommunityExposure> createState() => _CommunityExposureState();
}

class _CommunityExposureState extends State<CommunityExposure> {
  Timer? _timer;
  int _visibleTicks = 0;
  bool _sent = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _watch();
  }

  @override
  void didUpdateWidget(CommunityExposure old) {
    super.didUpdateWidget(old);
    if (old.onExpose == null && widget.onExpose != null) _watch();
  }

  void _watch() {
    _timer?.cancel();
    if (_sent ||
        widget.onExpose == null ||
        !TickerMode.valuesOf(context).enabled) {
      return;
    }
    _timer = Timer.periodic(const Duration(milliseconds: 400), (_) {
      if (!mounted || ModalRoute.isCurrentOf(context) == false) return;
      final box = context.findRenderObject();
      if (box is! RenderBox || !box.hasSize || !box.attached) return;
      final offset = box.localToGlobal(Offset.zero);
      final screen = MediaQuery.sizeOf(context).height;
      final fraction =
          ((offset.dy + box.size.height).clamp(0, screen) -
              offset.dy.clamp(0, screen)) /
          box.size.height;
      _visibleTicks = fraction >= .55 ? _visibleTicks + 1 : 0;
      if (_visibleTicks >= 2) {
        _sent = true;
        _timer?.cancel();
        widget.onExpose?.call();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
