import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/ui/loading/inline_progress.dart';
import '../../../domain/models/academic.dart';
import '../../../domain/models/community.dart';
import '../../../domain/models/messaging.dart';
import '../../community/widgets/community_actions.dart';
import '../../core/ui/navigation/app_motion.dart';
import '../../core/ui/buttons/app_icon_button.dart';
import '../../core/ui/navigation/app_screen_header.dart';
import '../../community/widgets/community_media.dart';
import '../../core/ui/avatars/member_avatar.dart';
import '../../core/ui/feedback/content_state.dart';
import '../../core/ui/loading/skeleton.dart';
import '../view_models/messaging_inbox_model.dart';
import 'academic_discovery.dart';
import 'messaging_inbox_controls.dart';
import 'messaging_scope.dart';

class MessagingInbox extends StatefulWidget {
  const MessagingInbox({super.key});
  @override
  State<MessagingInbox> createState() => _MessagingInboxState();
}

class _MessagingInboxState extends State<MessagingInbox>
    with SingleTickerProviderStateMixin {
  late final MessagingInboxModel model;
  late final TabController tabs;
  final search = TextEditingController();
  final scroll = ScrollController();
  String? joining;

  @override
  void initState() {
    super.initState();
    model = MessagingInboxModel(
      MessagingScope.of(context, listen: false).session,
    );
    tabs = TabController(length: InboxSection.values.length, vsync: this);
    scroll.addListener(_nearEnd);
    unawaited(model.load());
  }

  @override
  void dispose() {
    tabs.dispose();
    model.dispose();
    search.dispose();
    scroll.dispose();
    super.dispose();
  }

  void _nearEnd() {
    if (scroll.hasClients &&
        scroll.position.extentAfter < 280 &&
        model.error == null) {
      unawaited(model.load(more: true));
    }
  }

  void _select(InboxSection section) {
    if (model.section == section && !model.archived) return;
    search.clear();
    if (scroll.hasClients) scroll.jumpTo(0);
    model.select(section);
  }

  Future<void> _open(String id, {required bool official}) async {
    await context.push<void>(
      '/messages/$id${official ? '?section=announcement' : ''}',
    );
    if (mounted) await model.load();
  }

  Future<void> _openSpace(AcademicSpace space) async {
    if (joining != null) return;
    if (!space.joined) {
      final accepted = await communityConfirm(
        context,
        'Join ${space.title}?',
        'Join to read and participate according to the space permissions.',
        confirm: 'Join',
      );
      if (!mounted || !accepted || joining != null) return;
      setState(() => joining = space.id);
      var joined = false;
      await communityCommand(context, () async {
        await model.academic.join(space.id);
        joined = true;
      });
      if (!mounted) return;
      setState(() => joining = null);
      if (!joined) return;
    }
    await _open(space.id, official: space.official);
  }

  Future<void> _create() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final route = await communityMenu<String>(
      context,
      child: const MessagingCreateMenu(),
    );
    if (!mounted || route == null) return;
    await context.push<void>(route);
    if (mounted) await model.load();
  }

  @override
  Widget build(BuildContext context) {
    final sync = MessagingScope.of(context).session;
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppScreenHeader(
        title: 'Messages',
        onBack: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/');
          }
        },
        actions: [
          AppIconButton(
            tooltip: 'Messaging settings',
            icon: Icons.settings_outlined,
            onPressed: () => context.push('/messages/privacy'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Create conversation',
        shape: const CircleBorder(),
        elevation: 0,
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Theme.of(context).colorScheme.onPrimary,
        onPressed: _create,
        child: const Icon(Icons.add_rounded),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 660),
            child: ListenableBuilder(
              listenable: model,
              builder: (context, _) => Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
                    child: MessagingSearch(
                      controller: search,
                      label: model.archived
                          ? 'Search archived conversations'
                          : model.section.searchHint,
                      onChanged: model.search,
                    ),
                  ),
                  MessagingInboxTabs(controller: tabs, onSelected: _select),
                  if (model.section == InboxSection.inbox)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: MessagingInboxOptions(
                        model: model,
                        onArchive: () {
                          if (model.archived) {
                            _select(InboxSection.inbox);
                          } else {
                            search.clear();
                            if (scroll.hasClients) scroll.jumpTo(0);
                            model.showArchive();
                          }
                        },
                      ),
                    ),
                  if (sync.reconnecting)
                    const MessagingStatus(
                      text: 'Reconnecting',
                      icon: Icons.wifi_off_rounded,
                    ),
                  Expanded(
                    child: SectionFade(
                      selection: (model.section, model.archived),
                      child: RefreshIndicator(
                        onRefresh: model.load,
                        child: ListView.builder(
                          controller: scroll,
                          physics: const AlwaysScrollableScrollPhysics(),
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: const EdgeInsets.fromLTRB(12, 6, 12, 92),
                          itemCount:
                              (model.discovery
                                  ? model.spaces.length
                                  : model.conversations.length) +
                              1,
                          itemBuilder: (context, index) {
                            if (model.discovery &&
                                index < model.spaces.length) {
                              final space = model.spaces[index];
                              return AcademicSpaceTile(
                                key: ValueKey(space.id),
                                space: space,
                                working: joining == space.id,
                                onOpen: () => _openSpace(space),
                              );
                            }
                            if (!model.discovery &&
                                index < model.conversations.length) {
                              final thread = model.conversations[index];
                              return ConversationRow(
                                key: ValueKey(thread.id),
                                thread: thread,
                                onTap: () =>
                                    _open(thread.id, official: thread.official),
                              );
                            }
                            return MessagingInboxFooter(model: model);
                          },
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MessagingInboxFooter extends StatelessWidget {
  const MessagingInboxFooter({super.key, required this.model});

  final MessagingInboxModel model;

  @override
  Widget build(BuildContext context) {
    final empty = model.conversations.isEmpty && model.spaces.isEmpty;
    if (model.loading && empty) return const MessagingSkeleton();
    if (model.error != null) {
      return ContentState(
        title:
            '${model.archived ? 'Archive' : model.section.label} unavailable',
        message: switch (model.error) {
          CommunityFailure(:final message) => message,
          _ => 'Check your connection and try again.',
        },
        onRetry: model.load,
        compact: true,
      );
    }
    if (empty) {
      final (title, message) = model.query.isNotEmpty
          ? ('No matches', 'Try another search.')
          : model.archived
          ? (
              'No archived conversations',
              'Conversations you archive appear here.',
            )
          : switch (model.section) {
              InboxSection.inbox => (
                'No conversations',
                'Start a chat or create a private group.',
              ),
              InboxSection.study => (
                'No joined study rooms',
                'Search by room name or course to find a room.',
              ),
              InboxSection.channels => (
                'No joined channels',
                'Search by channel or department to find a channel.',
              ),
              InboxSection.requests => (
                'No requests',
                'New message requests and invitations appear here.',
              ),
            };
      return Column(
        children: [
          ContentState(
            title: title,
            message: message,
            icon: Icons.chat_bubble_outline_rounded,
            compact: true,
          ),
          if (model.query.isEmpty &&
              !model.archived &&
              model.section.academicKind != null)
            TextButton(
              onPressed: () async {
                final study = model.section == InboxSection.study;
                await context.push<void>(
                  '/messages/discover${study ? '?tab=study' : ''}',
                );
                if (context.mounted) await model.load();
              },
              child: Text(
                model.section == InboxSection.study
                    ? 'Browse study rooms'
                    : 'Browse official channels',
              ),
            ),
        ],
      );
    }
    if (model.loadingMore) {
      return const InlineProgress('Loading more conversations…');
    }
    if (model.next == null) return const SizedBox.shrink();
    return Center(
      child: TextButton(
        onPressed: model.loading ? null : () => model.load(more: true),
        child: const Text('Load more'),
      ),
    );
  }
}

class ConversationRow extends StatelessWidget {
  const ConversationRow({super.key, required this.thread, required this.onTap});
  final Conversation thread;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final unread = thread.unread > 0 || thread.markedUnread || thread.invited;
    final time = DateUtils.isSameDay(thread.activity, DateTime.now())
        ? DateFormat.jm().format(thread.activity)
        : DateFormat.MMMd().format(thread.activity);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: unread ? colors.surfaceContainerLow : colors.surface,
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
            child: Row(
              children: [
                ConversationAvatar(thread: thread, size: 46),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        thread.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: unread
                              ? FontWeight.w700
                              : FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        thread.preview,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      time,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: unread
                            ? colors.primary
                            : colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 5,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (thread.pinned)
                          Icon(
                            Icons.push_pin_outlined,
                            size: 13,
                            color: colors.onSurfaceVariant,
                          ),
                        if (thread.muted)
                          Icon(
                            Icons.notifications_off_outlined,
                            size: 13,
                            color: colors.onSurfaceVariant,
                          ),
                        if (unread)
                          Badge(
                            label: Text(
                              thread.unread > 99
                                  ? '99+'
                                  : '${thread.unread > 0 ? thread.unread : 1}',
                            ),
                            backgroundColor: colors.primary,
                            textColor: colors.onPrimary,
                          ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ConversationAvatar extends StatelessWidget {
  const ConversationAvatar({super.key, required this.thread, this.size = 42});
  final Conversation thread;
  final double size;
  @override
  Widget build(BuildContext context) {
    final scope = MessagingScope.of(context, listen: false);
    if (!thread.group) {
      return MemberAvatar(
        identity: thread.peer,
        loadAvatar: scope.profiles.avatar,
        size: size,
      );
    }
    final colors = Theme.of(context).colorScheme;
    return SizedBox.square(
      dimension: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * .33),
        child: thread.image == null
            ? ColoredBox(
                color: colors.primaryContainer,
                child: Icon(
                  thread.official
                      ? Icons.account_balance_outlined
                      : thread.study
                      ? Icons.menu_book_outlined
                      : Icons.groups_2_outlined,
                  color: colors.onPrimaryContainer,
                  size: size * .52,
                ),
              )
            : CommunityMedia(
                repository: scope.session.repository.media,
                image: thread.image!,
                label: 'Group image',
              ),
      ),
    );
  }
}

class MessagingSearch extends StatelessWidget {
  const MessagingSearch({
    super.key,
    required this.controller,
    required this.label,
    required this.onChanged,
  });
  final TextEditingController controller;
  final String label;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return TextField(
      controller: controller,
      maxLength: 100,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: label,
        prefixIcon: const Icon(Icons.search_rounded, size: 21),
        counterText: '',
        filled: true,
        fillColor: colors.surfaceContainerLow,
        enabledBorder: OutlineInputBorder(
          borderSide: BorderSide.none,
          borderRadius: BorderRadius.circular(20),
        ),
      ),
    );
  }
}

class MessagingStatus extends StatelessWidget {
  const MessagingStatus({super.key, required this.text, required this.icon});
  final String text;
  final IconData icon;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      color: colors.surfaceContainerLow,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 16, color: colors.primary),
          const SizedBox(width: 8),
          Flexible(
            child: Text(text, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}

class MessagingSkeleton extends StatelessWidget {
  const MessagingSkeleton({super.key});
  @override
  Widget build(BuildContext context) => SkeletonGroup(
    label: 'Loading messages',
    child: Column(
      children: [
        for (var i = 0; i < 5; i++)
          const Padding(
            padding: EdgeInsets.all(12),
            child: Row(
              children: [
                SkeletonAvatar(size: 43),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonText(width: 128),
                      SizedBox(height: 8),
                      SkeletonText(width: 205),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
