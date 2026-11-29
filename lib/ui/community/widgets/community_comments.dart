import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../data/repositories/community_repository.dart';
import '../../../domain/models/community.dart';
import '../../core/ui/form_message.dart';
import '../view_models/community_comments_model.dart';
import 'community_actions.dart';
import 'community_author.dart';
import 'community_discussion.dart';
import 'community_post_card.dart';

class CommunityComments extends StatefulWidget {
  const CommunityComments({
    super.key,
    required this.repository,
    required this.post,
    required this.loadAvatar,
    this.postHeader,
    this.discussionKey,
    this.onChanged,
  });
  final CommunityRepository repository;
  final CommunityEntry post;
  final CommunityAvatarLoader loadAvatar;
  final Widget? postHeader;
  final Key? discussionKey;
  final VoidCallback? onChanged;
  @override
  State<CommunityComments> createState() => _CommunityCommentsState();
}

class _CommunityCommentsState extends State<CommunityComments> {
  late final model = CommunityCommentsModel(widget.repository, widget.post);
  final _text = TextEditingController();
  final _focus = FocusNode();
  final _sheet = DraggableScrollableController();
  final _replyAnchor = GlobalKey();
  final _drafts = <String?, String>{};

  @override
  void initState() {
    super.initState();
    unawaited(model.load(reset: true));
    widget.repository.addListener(_invalidate);
    _focus.addListener(_expandForKeyboard);
  }

  void _invalidate() {
    if (!mounted) return;
    _drafts[model.parent?.id] = _text.text;
    _text.text = _drafts[null] ?? '';
    unawaited(model.revalidate());
  }

  void _expandForKeyboard() {
    if (_focus.hasFocus) _resize(.96);
  }

  void _resize(double size) {
    if (!_sheet.isAttached) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _sheet.jumpTo(size);
    } else {
      unawaited(
        _sheet.animateTo(
          size,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        ),
      );
    }
  }

  Future<void> _thread(CommunityComment? comment, {bool write = false}) async {
    if (model.sending) return;
    _drafts[model.parent?.id] = _text.text;
    _text.text = _drafts[comment?.id] ?? '';
    if (!write) _focus.unfocus();
    await model.thread(comment);
    if (!mounted) return;
    if (widget.discussionKey != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showDiscussion();
      });
    }
    if (mounted && write && model.canWrite) _focus.requestFocus();
  }

  @override
  void dispose() {
    widget.repository.removeListener(_invalidate);
    _text.dispose();
    _focus.dispose();
    _sheet.dispose();
    model.dispose();
    super.dispose();
  }

  Future<void> _options(CommunityComment comment) async {
    final action = await communityMenu<String>(
      context,
      child: CommunityMenuBody(
        title: 'Comment options',
        children: [
          if (comment.isOwn || widget.post.isOwn)
            const CommunityMenuOption(
              'Delete comment',
              Icons.delete_outline,
              'delete',
            ),
          if (!comment.isOwn)
            const CommunityMenuOption(
              'Report comment',
              Icons.flag_outlined,
              'report',
            ),
        ],
      ),
    );
    if (!mounted) return;
    if (action == 'delete' &&
        await communityConfirm(
          context,
          'Delete comment?',
          'Any replies under this comment will also be removed.',
        )) {
      if (await model.remove(comment) && mounted) widget.onChanged?.call();
    }
    if (action == 'report' && mounted) {
      await communityMenu<void>(
        context,
        child: CommunityReportSheet(
          repository: widget.repository,
          kind: 'comment',
          id: comment.id,
        ),
      );
    }
  }

  Future<void> _send(ScrollController? scroll) async {
    final draft = _text.text;
    if (!await model.send(draft) || !mounted) return;
    if (_text.text == draft) _text.clear();
    _drafts.remove(model.parent?.id);
    if (scroll?.hasClients == true) scroll!.jumpTo(0);
    _showDiscussion();
    widget.onChanged?.call();
  }

  void _showDiscussion() {
    final target = model.parent != null ? _replyAnchor : widget.discussionKey;
    if (target case final GlobalKey key) {
      if (key.currentContext case final anchor? when anchor.mounted) {
        unawaited(Scrollable.ensureVisible(anchor));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget discussion(ScrollController? scroll) => ListenableBuilder(
      listenable: model,
      builder: (context, _) => CommunityDiscussionBody(
        model: model,
        loadAvatar: widget.loadAvatar,
        scroll: scroll,
        postHeader: widget.postHeader,
        discussionKey: widget.discussionKey,
        replyAnchor: _replyAnchor,
        onOptions: _options,
        onThread: _thread,
        onResize: (expand) => _resize(expand ? .96 : .56),
        composer: CommunityCommentInput(
          text: _text,
          focus: _focus,
          isReply: model.parent != null,
          sending: model.sending,
          onSend: () => _send(scroll),
        ),
      ),
    );
    if (widget.postHeader != null) return discussion(null);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DraggableScrollableSheet(
        controller: _sheet,
        expand: false,
        initialChildSize: .56,
        minChildSize: .34,
        maxChildSize: .96,
        snap: true,
        snapSizes: const [.56],
        builder: (context, scroll) => Material(
          color: Theme.of(context).colorScheme.surface,
          clipBehavior: Clip.antiAlias,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          child: SafeArea(top: false, child: discussion(scroll)),
        ),
      ),
    );
  }
}

class CommunityDiscussionBody extends StatelessWidget {
  const CommunityDiscussionBody({
    super.key,
    required this.model,
    required this.loadAvatar,
    required this.scroll,
    required this.postHeader,
    required this.discussionKey,
    required this.replyAnchor,
    required this.onOptions,
    required this.onThread,
    required this.onResize,
    required this.composer,
  });

  final CommunityCommentsModel model;
  final CommunityAvatarLoader loadAvatar;
  final ScrollController? scroll;
  final Widget? postHeader;
  final Key? discussionKey;
  final Key replyAnchor;
  final ValueChanged<CommunityComment> onOptions;
  final Future<void> Function(CommunityComment?, {bool write}) onThread;
  final ValueChanged<bool> onResize;
  final Widget composer;

  @override
  Widget build(BuildContext context) {
    final inline = postHeader != null;
    final showPost = inline && model.parent == null;
    final header = CommunityDiscussionHeader(
      key: discussionKey,
      reply: model.parent != null,
      onBack: model.sending ? null : () => onThread(null),
      onResize: onResize,
      inline: inline,
    );
    final busy = model.loading && model.items.isEmpty;
    return Column(
      children: [
        if (!showPost) header,
        if (!showPost && busy)
          const LinearProgressIndicator(semanticsLabel: 'Loading comments'),
        Expanded(
          child: CustomScrollView(
            controller: scroll,
            slivers: [
              if (inline) SliverToBoxAdapter(child: postHeader),
              if (showPost) SliverToBoxAdapter(child: header),
              if (showPost && busy)
                const SliverToBoxAdapter(
                  child: LinearProgressIndicator(
                    semanticsLabel: 'Loading comments',
                  ),
                ),
              if (model.parent case final parent?)
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  sliver: SliverToBoxAdapter(
                    child: CommunityReplyContext(
                      key: replyAnchor,
                      comment: parent,
                    ),
                  ),
                ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                sliver: SliverList.builder(
                  itemCount: model.items.length,
                  itemBuilder: (context, index) {
                    final parent = model.parent;
                    final comment = model.items[index];
                    return CommentRow(
                      key: ValueKey(comment.id),
                      comment: comment,
                      loadAvatar: loadAvatar,
                      liked: model.liked(comment),
                      likePending: model.pending(comment),
                      onLike: () => model.toggle(comment),
                      onOptions: () => onOptions(comment),
                      onReply: parent == null
                          ? () => onThread(comment, write: true)
                          : null,
                      onOpenThread: parent == null && comment.replies > 0
                          ? () => onThread(comment)
                          : null,
                    );
                  },
                ),
              ),
              SliverToBoxAdapter(child: CommunityCommentsStatus(model: model)),
            ],
          ),
        ),
        if (model.sendError case final error?)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: FormMessage(error.toString()),
          ),
        if (model.canWrite) composer,
      ],
    );
  }
}

class CommunityCommentsStatus extends StatelessWidget {
  const CommunityCommentsStatus({super.key, required this.model});

  final CommunityCommentsModel model;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (!model.loading && model.error == null && model.items.isEmpty)
        Padding(
          padding: const EdgeInsets.all(22),
          child: Text(
            model.parent == null ? 'Start the conversation' : 'No replies yet',
          ),
        ),
      if (model.error case final error?)
        Padding(
          padding: const EdgeInsets.all(6),
          child: FormMessage(error.toString()),
        ),
      if (model.next != null || model.error != null)
        TextButton(
          onPressed: model.loading
              ? null
              : () => model.load(reset: model.items.isEmpty),
          child: Text(model.error != null ? 'Retry' : 'Load more'),
        ),
    ],
  );
}

class CommentRow extends StatelessWidget {
  const CommentRow({
    super.key,
    required this.comment,
    required this.loadAvatar,
    required this.liked,
    required this.likePending,
    required this.onLike,
    required this.onOptions,
    this.onReply,
    this.onOpenThread,
  });
  final CommunityComment comment;
  final CommunityAvatarLoader loadAvatar;
  final bool liked, likePending;
  final VoidCallback onLike, onOptions;
  final VoidCallback? onReply, onOpenThread;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final time = comment.createdAt?.toLocal();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: CommunityAuthor(
                  author: comment.author,
                  loadAvatar: loadAvatar,
                  size: 32,
                  subtitle: time == null
                      ? null
                      : DateFormat.MMMd().add_jm().format(time),
                ),
              ),
              CommunityPostAction(
                label: liked ? 'Unlike comment' : 'Like comment',
                onPressed: likePending ? null : onLike,
                icon: liked
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                size: 18,
                color: liked ? theme.colorScheme.error : null,
                count:
                    (comment.likes + (liked ? 1 : 0) - (comment.liked ? 1 : 0))
                        .clamp(0, 1000000000),
              ),
              IconButton(
                tooltip: 'Comment options',
                onPressed: onOptions,
                icon: const Icon(Icons.more_horiz),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 42, top: 2, right: 8),
            child: Text(comment.text, style: theme.textTheme.bodyMedium),
          ),
          if (onReply != null)
            Padding(
              padding: const EdgeInsets.only(left: 34),
              child: Wrap(
                children: [
                  TextButton(onPressed: onReply, child: const Text('Reply')),
                  if (onOpenThread != null)
                    TextButton(
                      onPressed: onOpenThread,
                      child: Text(
                        comment.replies == 1
                            ? 'View reply'
                            : 'View ${comment.replies} replies',
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
