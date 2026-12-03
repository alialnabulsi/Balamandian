import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show Bidi, DateFormat;

import '../../core/ui/loading/inline_progress.dart';
import '../../../domain/models/community.dart';
import '../../../domain/models/messaging.dart';
import '../../community/widgets/community_actions.dart';
import '../../core/ui/avatars/member_avatar.dart';
import '../view_models/calling_session.dart';
import 'messaging_inbox.dart' show ConversationAvatar;
import 'messaging_scope.dart';
import 'voice_call_sheets.dart';

class CallingHost extends InheritedNotifier<CallingSession> {
  CallingHost({
    super.key,
    required CallingSession calls,
    required Widget child,
    BackButtonDispatcher? backDispatcher,
  }) : super(
         notifier: calls,
         child: Overlay.wrap(
           child: _CallLayer(
             calls: calls,
             backDispatcher: backDispatcher,
             child: child,
           ),
         ),
       );

  static CallingSession? of(BuildContext context, {bool listen = true}) =>
      (listen
              ? context.dependOnInheritedWidgetOfExactType<CallingHost>()
              : context.getInheritedWidgetOfExactType<CallingHost>())
          ?.notifier;
}

class _CallLayer extends StatelessWidget {
  const _CallLayer({
    required this.calls,
    required this.child,
    required this.backDispatcher,
  });
  final CallingSession calls;
  final BackButtonDispatcher? backDispatcher;
  final Widget child;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: calls,
    builder: (context, _) {
      final full = calls.showing && !calls.minimized;
      return Stack(
        fit: StackFit.expand,
        children: [
          ExcludeSemantics(excluding: full, child: child),
          if (full)
            _VoiceCallNavigator(
              key: ValueKey(calls.call?.id ?? 'pending'),
              calls: calls,
              backDispatcher: backDispatcher,
            ),
          if (calls.showing && calls.minimized)
            Positioned(
              top: 0,
              left: 8,
              right: 8,
              child: SafeArea(
                bottom: false,
                child: VoiceStatusBar(calls: calls),
              ),
            ),
          if (!calls.showing && calls.notice != null)
            Positioned(
              bottom: 0,
              left: 12,
              right: 12,
              child: SafeArea(
                top: false,
                child: Material(
                  color: Theme.of(context).colorScheme.inverseSurface,
                  borderRadius: BorderRadius.circular(18),
                  child: ListTile(
                    title: Text(
                      calls.notice!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onInverseSurface,
                      ),
                    ),
                    trailing: IconButton(
                      tooltip: 'Dismiss call status',
                      color: Theme.of(context).colorScheme.onInverseSurface,
                      onPressed: calls.dismissNotice,
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _VoiceCallNavigator extends StatefulWidget {
  const _VoiceCallNavigator({
    super.key,
    required this.calls,
    required this.backDispatcher,
  });

  final CallingSession calls;
  final BackButtonDispatcher? backDispatcher;

  @override
  State<_VoiceCallNavigator> createState() => _VoiceCallNavigatorState();
}

class _VoiceCallNavigatorState extends State<_VoiceCallNavigator> {
  final _navigator = GlobalKey<NavigatorState>();
  ChildBackButtonDispatcher? _back;

  @override
  void initState() {
    super.initState();
    final back = widget.backDispatcher?.createChildBackButtonDispatcher();
    back?.addCallback(_handleBack);
    back?.takePriority();
    _back = back;
  }

  Future<bool> _handleBack() async {
    if (await _navigator.currentState?.maybePop() ?? false) return true;
    if (!mounted) return false;
    widget.calls.setMinimized(true);
    return true;
  }

  @override
  void dispose() {
    if (_back case final back?) {
      back.removeCallback(_handleBack);
      widget.backDispatcher?.forget(back);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => HeroControllerScope.none(
    child: ScaffoldMessenger(
      child: Navigator(
        key: _navigator,
        onGenerateRoute: (_) => MaterialPageRoute<void>(
          builder: (_) => ListenableBuilder(
            listenable: widget.calls,
            builder: (context, _) => VoiceCallScreen(calls: widget.calls),
          ),
        ),
      ),
    ),
  );
}

class VoiceStatusBar extends StatelessWidget {
  const VoiceStatusBar({super.key, required this.calls});
  final CallingSession calls;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      elevation: 4,
      color: colors.primaryContainer,
      borderRadius: BorderRadius.circular(16),
      child: ListTile(
        dense: true,
        leading: Icon(
          calls.call?.incoming == true
              ? Icons.call_received_rounded
              : Icons.phone_in_talk_outlined,
          color: colors.onPrimaryContainer,
        ),
        title: Text(
          calls.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: colors.onPrimaryContainer,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          calls.call?.incoming == true
              ? 'Incoming voice call'
              : 'Return to voice call',
          style: TextStyle(color: colors.onPrimaryContainer),
        ),
        trailing: Icon(
          Icons.open_in_full_rounded,
          color: colors.onPrimaryContainer,
        ),
        onTap: () => calls.setMinimized(false),
      ),
    );
  }
}

class VoiceCallScreen extends StatefulWidget {
  const VoiceCallScreen({super.key, required this.calls});
  final CallingSession calls;
  @override
  State<VoiceCallScreen> createState() => _VoiceCallScreenState();
}

class _VoiceCallScreenState extends State<VoiceCallScreen> {
  CallingSession get calls => widget.calls;
  late final Future<Conversation?> _conversation = _loadConversation();

  Future<Conversation?> _loadConversation() async {
    final thread = calls.call?.thread;
    if (thread == null) return null;
    try {
      return await calls.repository.thread(thread);
    } catch (_) {
      return null;
    }
  }

  Future<void> _chooseOutputs() => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (_) => VoiceOutputSheet(calls: calls),
  );

  Future<void> _chooseMembers() async {
    final thread = calls.call?.thread;
    if (thread == null) return;
    final sent = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (_) => VoiceInviteSheet(calls: calls, thread: thread),
    );
    if (mounted && sent == true) {
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(const SnackBar(content: Text('Invitations sent')));
    }
  }

  String _duration(DateTime start) {
    final seconds = DateTime.now().difference(start).inSeconds.clamp(0, 99999);
    return '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final type = Theme.of(context).textTheme;
    final call = calls.call;
    final incoming = call?.incoming == true;
    final since = call?.connectedAt ?? calls.localConnectedAt;
    final status = switch ((
      incoming,
      calls.connected,
      calls.reconnecting,
      calls.peers.any((p) => p.state == 'joined'),
      call?.kind,
    )) {
      (true, _, _, _, _) => 'Incoming voice call',
      (_, _, true, _, _) => 'Reconnecting…',
      (_, true, _, _, _) => since == null ? 'In call' : _duration(since),
      (_, _, _, true, _) => 'Connecting audio…',
      (_, _, _, _, null) => 'Starting call…',
      (_, _, _, _, 'direct') => 'Ringing…',
      _ => 'Waiting for people to join',
    };
    final photos = MessagingScope.of(context, listen: false).profiles.avatar;
    final other = call?.callerId == calls.user
        ? calls.peers.firstOrNull?.identity
        : call?.caller;
    return Scaffold(
      backgroundColor: colors.surface,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [colors.primaryContainer, colors.surface, colors.surface],
            stops: const [0, .52, 1],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 580),
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 22),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (constraints.maxHeight - 32).clamp(
                        0,
                        double.infinity,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: IconButton(
                            tooltip: 'Minimize voice call',
                            onPressed: () => calls.setMinimized(true),
                            icon: const Icon(
                              Icons.expand_more_rounded,
                              size: 29,
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          child: Column(
                            children: [
                              FutureBuilder<Conversation?>(
                                future: _conversation,
                                builder: (context, snapshot) {
                                  final thread = snapshot.data;
                                  if (thread != null &&
                                      (thread.group
                                          ? thread.image != null
                                          : thread.peer != null)) {
                                    return ClipOval(
                                      child: ConversationAvatar(
                                        thread: thread,
                                        size: 96,
                                      ),
                                    );
                                  }
                                  if (call?.kind == 'direct' && other != null) {
                                    return MemberAvatar(
                                      identity: other,
                                      loadAvatar: photos,
                                      size: 96,
                                    );
                                  }
                                  return CircleAvatar(
                                    radius: 48,
                                    backgroundColor: colors.primaryContainer,
                                    foregroundColor: colors.onPrimaryContainer,
                                    child: Icon(
                                      call?.kind == 'study'
                                          ? Icons.menu_book_outlined
                                          : call?.kind == 'group'
                                          ? Icons.groups_2_outlined
                                          : Icons.person_outline_rounded,
                                      size: 39,
                                    ),
                                  );
                                },
                              ),
                              const SizedBox(height: 16),
                              Text(
                                calls.title,
                                textAlign: TextAlign.center,
                                textDirection:
                                    Bidi.detectRtlDirectionality(calls.title)
                                    ? TextDirection.rtl
                                    : TextDirection.ltr,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: type.headlineMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                status,
                                style: type.titleMedium?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              if (call?.kind != 'direct' &&
                                  calls.peers.isNotEmpty) ...[
                                const SizedBox(height: 18),
                                Wrap(
                                  spacing: 14,
                                  runSpacing: 10,
                                  alignment: WrapAlignment.center,
                                  children: [
                                    for (final peer in calls.peers)
                                      Semantics(
                                        label:
                                            '${peer.identity?.displayName ?? 'Member'}, ${calls.speaking(peer.id)
                                                ? 'speaking'
                                                : calls.linked(peer.id)
                                                ? 'connected'
                                                : peer.state}',
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            DecoratedBox(
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                border: Border.all(
                                                  color: calls.speaking(peer.id)
                                                      ? colors.primary
                                                      : Colors.transparent,
                                                  width: 2,
                                                ),
                                              ),
                                              child: Padding(
                                                padding: const EdgeInsets.all(
                                                  2,
                                                ),
                                                child: MemberAvatar(
                                                  identity: peer.identity,
                                                  loadAvatar: photos,
                                                  size: 41,
                                                ),
                                              ),
                                            ),
                                            SizedBox(
                                              width: 80,
                                              child: Text(
                                                peer.identity?.displayName ??
                                                    'Member',
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                textAlign: TextAlign.center,
                                                style: type.labelSmall,
                                              ),
                                            ),
                                            if (peer.state == 'invited')
                                              Text(
                                                'Invited',
                                                style: type.labelSmall,
                                              ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                              if (calls.problem case final problem?)
                                Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  child: Text(
                                    problem,
                                    style: TextStyle(color: colors.error),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (incoming)
                          Wrap(
                            spacing: 30,
                            alignment: WrapAlignment.center,
                            children: [
                              VoiceControl(
                                label: 'Decline',
                                icon: Icons.call_end,
                                onTap: calls.busy
                                    ? null
                                    : () => unawaited(calls.respond('decline')),
                                destructive: true,
                              ),
                              VoiceControl(
                                label: 'Accept',
                                icon: Icons.call_rounded,
                                onTap: calls.busy
                                    ? null
                                    : () => unawaited(calls.respond('join')),
                                prominent: true,
                              ),
                            ],
                          )
                        else if (call?.joined == true)
                          Wrap(
                            spacing: 8,
                            runSpacing: 14,
                            alignment: WrapAlignment.center,
                            children: [
                              if (!calls.prepared)
                                VoiceControl(
                                  label: 'Resume audio',
                                  icon: Icons.mic_none,
                                  onTap: calls.busy
                                      ? null
                                      : () =>
                                            unawaited(calls.respond('restart')),
                                  prominent: true,
                                ),
                              if (calls.prepared)
                                VoiceControl(
                                  label: calls.muted ? 'Unmute' : 'Mute',
                                  icon: calls.muted
                                      ? Icons.mic_off_outlined
                                      : Icons.mic_none,
                                  onTap: () => calls.setMuted(!calls.muted),
                                  selected: calls.muted,
                                ),
                              if (calls.prepared)
                                VoiceControl(
                                  label: 'Speaker',
                                  icon: calls.speaker
                                      ? Icons.volume_up_rounded
                                      : Icons.volume_up_outlined,
                                  selected: calls.speaker,
                                  onTap: () => communityCommand(
                                    context,
                                    calls.toggleSpeaker,
                                  ),
                                ),
                              if (calls.prepared)
                                VoiceControl(
                                  label: 'Audio devices',
                                  icon: Icons.headphones_outlined,
                                  onTap: _chooseOutputs,
                                ),
                              if (call!.kind != 'direct')
                                VoiceControl(
                                  label: 'Invite',
                                  icon: Icons.person_add_alt_1_outlined,
                                  onTap: _chooseMembers,
                                ),
                              VoiceControl(
                                label: calls.connected ? 'Leave' : 'Cancel',
                                icon: Icons.call_end,
                                onTap: calls.busy
                                    ? null
                                    : () => unawaited(calls.respond('leave')),
                                destructive: true,
                              ),
                            ],
                          )
                        else
                          const CircularProgressIndicator(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class VoiceControl extends StatelessWidget {
  const VoiceControl({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.destructive = false,
    this.prominent = false,
    this.selected = false,
  });
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool destructive, prominent, selected;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      width: 64,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton.filled(
            tooltip: label,
            isSelected: selected,
            onPressed: onTap,
            style: IconButton.styleFrom(
              minimumSize: const Size.square(55),
              backgroundColor: destructive
                  ? colors.error
                  : prominent
                  ? colors.primary
                  : selected
                  ? colors.primaryContainer
                  : colors.surfaceContainerHighest,
              foregroundColor: destructive
                  ? colors.onError
                  : prominent
                  ? colors.onPrimary
                  : selected
                  ? colors.onPrimaryContainer
                  : colors.onSurfaceVariant,
            ),
            icon: Icon(icon),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ],
      ),
    );
  }
}

class VoiceHistory extends StatefulWidget {
  const VoiceHistory({super.key, required this.calls, required this.thread});
  final CallingSession calls;
  final Conversation thread;
  @override
  State<VoiceHistory> createState() => _VoiceHistoryState();
}

class _VoiceHistoryState extends State<VoiceHistory> {
  final items = <CommunityJson>[];
  String? next, error;
  bool busy = true;
  @override
  void initState() {
    super.initState();
    unawaited(load());
  }

  Future<void> load() async {
    try {
      final result = await widget.calls.repository.object(
        'calls/history/${widget.thread.id}',
        query: {'before': ?next},
      );
      if (mounted) {
        setState(() {
          items.addAll((result['items'] as List).cast<CommunityJson>());
          next = result['next'] as String?;
          busy = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          error = 'Call history could not load.';
          busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
      children: [
        Text(
          'Voice call history',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        if (busy) const InlineProgress('Loading call history…'),
        if (error != null) Text(error!),
        if (items.isEmpty && !busy && error == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Text('No calls in this conversation yet.'),
          ),
        for (final row in items)
          ListTile(
            leading: Icon(
              row['callerId'] == widget.calls.user
                  ? Icons.call_made_rounded
                  : Icons.call_received_rounded,
            ),
            title: Text(switch (row['state']) {
              'missed' => 'Missed voice call',
              'declined' => 'Declined voice call',
              _ =>
                row['callerId'] == widget.calls.user
                    ? 'Outgoing voice call'
                    : 'Incoming voice call',
            }),
            subtitle: Text(
              '${DateFormat.MMMd().add_jm().format(DateTime.parse(row['createdAt'] as String).toLocal())} · ${row['endReason'] ?? 'In progress'}${(row['duration'] as int) > 0 ? ' · ${row['duration']}s' : ''}',
            ),
            trailing: IconButton(
              tooltip: 'Call back',
              icon: const Icon(Icons.call_outlined),
              onPressed: () => Navigator.pop(context, true),
            ),
          ),
        if (next != null)
          TextButton(
            onPressed: () => unawaited(load()),
            child: const Text('More calls'),
          ),
      ],
    ),
  );
}

class ConversationCallActions extends StatelessWidget {
  const ConversationCallActions({
    super.key,
    required this.calls,
    required this.thread,
  });
  final CallingSession calls;
  final Conversation thread;
  Future<void> _call(BuildContext context) => communityCommand(
    context,
    () => calls.start(thread.id, thread.name, activeId: thread.activeCallId),
  );
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        tooltip: 'Voice call history',
        icon: const Icon(Icons.history_rounded),
        onPressed: () async {
          final callback = await showModalBottomSheet<bool>(
            context: context,
            showDragHandle: true,
            builder: (_) => VoiceHistory(calls: calls, thread: thread),
          );
          if (callback == true && context.mounted) await _call(context);
        },
      ),
      IconButton(
        tooltip: thread.activeCallId == null
            ? 'Start voice call'
            : 'Join ongoing voice call',
        icon: Icon(
          thread.activeCallId == null
              ? Icons.call_outlined
              : Icons.phone_in_talk_rounded,
        ),
        onPressed: calls.busy ? null : () => _call(context),
      ),
    ],
  );
}
