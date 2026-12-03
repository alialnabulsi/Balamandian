import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../data/repositories/community_repository.dart';
import '../../../domain/models/community.dart';
import '../../core/ui/navigation/app_motion.dart';
import '../../messaging/widgets/messaging_scope.dart';
import 'community_actions.dart';
import 'community_author.dart';
import 'community_reaction_icon.dart';
import 'story_reply_composer.dart';
import 'story_viewer_chrome.dart';
import 'story_viewers.dart';

class CommunityStoryViewer extends StatefulWidget {
  const CommunityStoryViewer({
    super.key,
    required this.repository,
    required this.entries,
    required this.loadAvatar,
    this.following = const [],
  }) : assert(entries.length > 0);

  final CommunityRepository repository;
  final List<CommunityEntry> entries;
  final CommunityAvatarLoader loadAvatar;
  final List<List<CommunityEntry>> following;

  @override
  State<CommunityStoryViewer> createState() => _CommunityStoryViewerState();
}

class _CommunityStoryViewerState extends State<CommunityStoryViewer>
    with SingleTickerProviderStateMixin {
  late final _progress =
      AnimationController(vsync: this, duration: const Duration(seconds: 7))
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed) _step(1);
        });
  late final _stories = [
    ...widget.entries.reversed,
    for (final author in widget.following)
      ...author.reversed.where((story) => !story.seen),
  ];
  late int _index = widget.entries.reversed
      .toList()
      .indexWhere((item) => !item.seen)
      .clamp(0, widget.entries.length - 1);
  final _unavailable = <String>{};
  late Future<CommunityEntry> _request;
  late final AppLifecycleListener _lifecycle;
  final _replyFocus = FocusNode();
  final _pendingLikes = <String>{};
  CommunityEntry? _current;
  Timer? _expiry;
  int _generation = 0;
  bool _ready = false, _holding = false, _modal = false;
  bool _inactive = false, _reduced = false;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _load();
    widget.repository.addListener(_refresh);
    _replyFocus.addListener(_syncPlayback);
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        final inactive = state != AppLifecycleState.resumed;
        if (inactive == _inactive) return;
        _inactive = inactive;
        if (inactive) {
          _syncPlayback();
        } else {
          _refresh(retainProgress: true);
        }
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = reduceAppMotion(context);
    _syncPlayback();
  }

  void _load({bool retainProgress = false}) {
    final generation = ++_generation;
    _expiry?.cancel();
    _progress.stop();
    if (!retainProgress) _progress.reset();
    _ready = _holding = false;
    _current = null;
    final id = _stories[_index].id;
    _request = widget.repository
        .entry(id)
        .then(
          (story) {
            if (mounted && generation == _generation) {
              _current = story;
              _expiry = Timer(
                story.expiresAt?.difference(DateTime.now()) ?? Duration.zero,
                _expire,
              );
            }
            return story;
          },
          onError: (Object error, StackTrace stack) {
            if (mounted &&
                generation == _generation &&
                error is CommunityFailure &&
                error.unavailable) {
              _unavailable.add(id);
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && generation == _generation) {
                  _step(1, expired: true);
                }
              });
            }
            Error.throwWithStackTrace(error, stack);
          },
        );
  }

  void _refresh({bool retainProgress = false}) {
    if (mounted) setState(() => _load(retainProgress: retainProgress));
  }

  void _syncPlayback() {
    if (_ready &&
        !_holding &&
        !_modal &&
        !_inactive &&
        !_replyFocus.hasFocus &&
        !_reduced) {
      if (!_progress.isAnimating) _progress.forward();
    } else {
      _progress.stop();
    }
  }

  void _expire() {
    if (!mounted || _inactive) return;
    if (_modal) {
      setState(() => _ready = false);
      return;
    }
    _step(1, expired: true);
  }

  void _close() {
    if (_closing) return;
    _closing = true;
    _progress.stop();
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      GoRouter.of(context).go('/');
    }
  }

  void _step(int delta, {bool expired = false}) {
    if (!mounted || _modal || _inactive || _closing) return;
    if (_replyFocus.hasFocus) {
      _replyFocus.unfocus();
      if (!expired) return;
    }
    var next = _index + delta;
    while (next >= 0 &&
        next < _stories.length &&
        (_unavailable.contains(_stories[next].id) ||
            !_stillAvailable(_stories[next]))) {
      next += delta;
    }
    if (next < 0) {
      _progress.reset();
      _syncPlayback();
    } else if (next >= _stories.length) {
      _close();
    } else {
      setState(() {
        _index = next;
        _load();
      });
    }
  }

  void _imageReady(CommunityEntry story) {
    if (!mounted || _ready || _current?.id != story.id) return;
    _ready = true;
    if (!story.seen) {
      unawaited(
        widget.repository.recordStoryView(story).catchError((Object _) {}),
      );
    }
    _syncPlayback();
  }

  Future<void> _withModal(Future<void> Function() present) async {
    if (_modal) return;
    _modal = true;
    _replyFocus.unfocus();
    _syncPlayback();
    try {
      await present();
    } finally {
      _modal = false;
      if (mounted) {
        if (_unavailable.contains(_stories[_index].id) ||
            (_current != null && !_stillAvailable(_current))) {
          _expire();
        } else if (ModalRoute.isCurrentOf(context) != false) {
          _syncPlayback();
        }
      }
    }
  }

  Future<void> _like(CommunityEntry story) async {
    final current = _current;
    if (current?.id != story.id ||
        current!.isOwn ||
        (!current.canLike && !current.liked) ||
        !_pendingLikes.add(story.id)) {
      return;
    }
    final generation = _generation;
    final liked = !current.liked;
    setState(() => _current = current.withInteraction(liked: liked));
    try {
      await widget.repository.mutate(
        'entries/${story.id}/like',
        method: liked ? 'PUT' : 'DELETE',
      );
      if (mounted && generation != _generation && _current?.id == story.id) {
        _refresh(retainProgress: true);
      }
    } catch (error) {
      if (mounted && generation == _generation) {
        setState(() => _current = current);
        if (error is CommunityFailure && error.unavailable) _refresh();
        communityFeedback(
          context,
          error is CommunityFailure
              ? error.message
              : 'Could not update your story like.',
        );
      }
    } finally {
      _pendingLikes.remove(story.id);
      if (mounted) setState(() {});
    }
  }

  Future<void> _viewers(CommunityEntry story) => _withModal(
    () => communityMenu<void>(
      context,
      child: StoryViewers(
        repository: widget.repository,
        story: story,
        loadAvatar: widget.loadAvatar,
      ),
    ),
  );

  Future<void> _options(CommunityEntry story) => _withModal(() async {
    final action = await communityMenu<String>(
      context,
      child: CommunityMenuBody(
        title: 'Story options',
        children: [
          if (story.isOwn)
            const CommunityMenuOption(
              'Delete story',
              Icons.delete_outline,
              'delete',
            )
          else
            const CommunityMenuOption(
              'Report story',
              Icons.flag_outlined,
              'report',
            ),
        ],
      ),
    );
    if (!mounted || _current?.id != story.id || !_stillAvailable(story)) return;
    if (action == 'report') {
      await communityMenu<void>(
        context,
        child: CommunityReportSheet(
          repository: widget.repository,
          kind: 'story',
          id: story.id,
        ),
      );
    } else if (action == 'delete' &&
        await communityConfirm(
          context,
          'Delete this story?',
          'This removes the story immediately.',
        ) &&
        mounted) {
      await communityCommand(context, () async {
        await widget.repository.mutate('entries/${story.id}', method: 'DELETE');
        if (mounted) _close();
      });
    }
  });

  @override
  void dispose() {
    widget.repository.removeListener(_refresh);
    _lifecycle.dispose();
    _expiry?.cancel();
    _replyFocus.dispose();
    _progress.dispose();
    super.dispose();
  }

  bool _stillAvailable(CommunityEntry? story) =>
      story?.expiresAt?.isAfter(DateTime.now()) == true;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: Scaffold(
      backgroundColor: Colors.black,
      resizeToAvoidBottomInset: false,
      body: FutureBuilder<CommunityEntry>(
        future: _request,
        builder: (context, snapshot) {
          final author = _stories[_index].author.id;
          final authorStories = _stories
              .where((story) => story.author.id == author)
              .toList();
          final story =
              snapshot.connectionState == ConnectionState.done &&
                  _stillAvailable(_current)
              ? _current
              : null;
          final messaging = MessagingScope.maybeOf(
            context,
            listen: false,
          )?.session.repository;
          return Stack(
            fit: StackFit.expand,
            children: [
              if (story != null && story.media.isNotEmpty)
                CommunityStoryFrame(
                  story: story,
                  repository: widget.repository,
                  onHold: (value) {
                    _holding = value;
                    _syncPlayback();
                  },
                  onStep: _step,
                  onReady: () => _imageReady(story),
                )
              else if (snapshot.connectionState != ConnectionState.done)
                const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                )
              else
                Center(
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    children: [
                      TextButton(
                        onPressed: _refresh,
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Story unavailable · Retry'),
                      ),
                      if (_index + 1 < _stories.length)
                        TextButton(
                          onPressed: () => _step(1),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Next story'),
                        ),
                    ],
                  ),
                ),
              Align(
                alignment: Alignment.topCenter,
                child: StoryViewerHeader(
                  progress: _progress,
                  index: authorStories.indexWhere(
                    (story) => story.id == _stories[_index].id,
                  ),
                  total: authorStories.length,
                  story: story,
                  loadAvatar: widget.loadAvatar,
                  onOptions: story == null ? null : () => _options(story),
                  onClose: _close,
                ),
              ),
              if (story != null)
                Align(
                  alignment: Alignment.bottomCenter,
                  child: StoryViewerFooter(
                    caption: story.caption,
                    actions: story.isOwn
                        ? Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: TextButton.icon(
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () => _viewers(story),
                              icon: const Icon(Icons.people_outline_rounded),
                              label: const Text('Viewers'),
                            ),
                          )
                        : Row(
                            children: [
                              if (messaging != null)
                                Expanded(
                                  child: StoryReplyComposer(
                                    key: ValueKey(story.id),
                                    messaging: messaging,
                                    story: story,
                                    focus: _replyFocus,
                                  ),
                                )
                              else
                                const Spacer(),
                              if (story.canLike || story.liked)
                                IconButton(
                                  tooltip: story.liked
                                      ? 'Unlike story'
                                      : 'Like story',
                                  color: Colors.white,
                                  onPressed: _pendingLikes.contains(story.id)
                                      ? null
                                      : () => _like(story),
                                  icon: CommunityReactionIcon(
                                    icon: story.liked
                                        ? Icons.favorite_rounded
                                        : Icons.favorite_border_rounded,
                                    color: story.liked
                                        ? const Color(0xffff6982)
                                        : null,
                                    size: 25,
                                  ),
                                ),
                            ],
                          ),
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}
