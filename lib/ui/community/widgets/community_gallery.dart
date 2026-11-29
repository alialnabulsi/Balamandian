import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../data/repositories/community_repository.dart';
import '../../../domain/models/community.dart';
import 'community_media.dart';

class CommunityGallery extends StatefulWidget {
  const CommunityGallery({
    super.key,
    required this.post,
    required this.repository,
    required this.detail,
    this.initialPhoto = 0,
    this.like,
    this.onReturn,
  });
  final CommunityEntry post;
  final CommunityRepository repository;
  final bool detail;
  final int initialPhoto;
  final VoidCallback? like, onReturn;
  @override
  State<CommunityGallery> createState() => _CommunityGalleryState();
}

class _CommunityGalleryState extends State<CommunityGallery>
    with SingleTickerProviderStateMixin {
  late int _index = widget.initialPhoto.clamp(0, widget.post.media.length - 1);
  late final _pages = PageController(initialPage: _index);
  late final _heart = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );

  void _doubleTap() {
    widget.like?.call();
    if (!MediaQuery.disableAnimationsOf(context)) _heart.forward(from: 0);
  }

  @override
  void dispose() {
    _heart.dispose();
    _pages.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(CommunityGallery old) {
    super.didUpdateWidget(old);
    if (_index >= widget.post.media.length) _index = 0;
    if (old.post.liked && !widget.post.liked) _heart.reset();
  }

  Future<void> _open(BuildContext context, CommunityImage image) async {
    if (!widget.detail) {
      await context.push<void>(
        Uri(
          path: '/posts/${widget.post.id}',
          queryParameters: {if (_index > 0) 'photo': '$_index'},
        ).toString(),
      );
      if (mounted) widget.onReturn?.call();
      return;
    }
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: SafeArea(
          child: Stack(
            fit: StackFit.expand,
            children: [
              InteractiveViewer(
                child: CommunityMedia(
                  repository: widget.repository,
                  image: image,
                  full: true,
                  fit: BoxFit.contain,
                ),
              ),
              Align(
                alignment: Alignment.topRight,
                child: IconButton(
                  color: Colors.white,
                  tooltip: 'Close photo',
                  onPressed: () => Navigator.pop(dialogContext),
                  icon: const Icon(Icons.close),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final media = widget.post.media;
    final selected = media[_index];
    final ratio = (selected.width / selected.height).clamp(.62, 2.4);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: ratio),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) =>
          AspectRatio(aspectRatio: value, child: child),
      child: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _pages,
            allowImplicitScrolling: true,
            itemCount: media.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (context, i) => GestureDetector(
              onTap: () => _open(context, media[i]),
              onDoubleTap: widget.like == null ? null : _doubleTap,
              child: ColoredBox(
                color: scheme.surfaceContainerLow,
                child: CommunityMedia(
                  repository: widget.repository,
                  image: media[i],
                  full: true,
                  fit:
                      i == _index &&
                          (media[i].width / media[i].height - ratio).abs() < .02
                      ? BoxFit.cover
                      : BoxFit.contain,
                  label: 'Post image ${i + 1} of ${media.length}',
                ),
              ),
            ),
          ),
          if (media.length > 1)
            Positioned(
              right: 10,
              top: 10,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: .64),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  child: Text(
                    '${_index + 1}/${media.length}',
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(color: Colors.white),
                  ),
                ),
              ),
            ),
          CommunityLikeBurst(animation: _heart),
        ],
      ),
    );
  }
}

class CommunityLikeBurst extends StatelessWidget {
  const CommunityLikeBurst({super.key, required this.animation});

  final Animation<double> animation;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: AnimatedBuilder(
        animation: animation,
        child: const Icon(
          Icons.favorite_rounded,
          color: Colors.white,
          size: 72,
          shadows: [Shadow(color: Colors.black45, blurRadius: 16)],
        ),
        builder: (context, child) {
          final value = animation.value;
          if (value == 0 || value == 1) return const SizedBox.shrink();
          return Center(
            child: Opacity(
              opacity: (1 - (value - .5) * 2).clamp(0.0, 1.0),
              child: Transform.scale(
                scale:
                    .72 +
                    .28 *
                        Curves.easeOutBack.transform(
                          (value * 3).clamp(0.0, 1.0),
                        ),
                child: child,
              ),
            ),
          );
        },
      ),
    ),
  );
}
