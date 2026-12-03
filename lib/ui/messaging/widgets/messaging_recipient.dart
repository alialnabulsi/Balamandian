import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/ui/loading/inline_progress.dart';
import '../../../data/repositories/community_repository.dart';
import '../../../domain/models/community.dart';
import '../../../domain/models/messaging.dart';
import '../../../domain/models/profile_models.dart';
import '../../community/widgets/community_actions.dart';
import '../../core/ui/avatars/member_avatar.dart';
import '../../core/ui/feedback/content_state.dart';
import '../../profile/view_models/member_list_view_model.dart';
import '../../core/ui/navigation/app_screen_header.dart';
import 'conversation_photo_picker.dart';
import 'campus_meeting_fields.dart';
import 'messaging_inbox.dart';
import 'messaging_scope.dart';

class MessagingRecipient extends StatefulWidget {
  const MessagingRecipient({
    super.key,
    this.group = false,
    this.invitation,
    this.post,
    this.forward,
    this.campusPlace,
    this.campusPeer,
    this.campusName,
    this.meetup = false,
  });
  final bool group;
  final String? invitation, post, forward;
  final String? campusPlace, campusPeer, campusName;
  final bool meetup;
  @override
  State<MessagingRecipient> createState() => _MessagingRecipientState();
}

class _MessagingRecipientState extends State<MessagingRecipient> {
  late final MessagingScope scope;
  late final MemberListViewModel members;
  final search = TextEditingController(),
      title = TextEditingController(),
      description = TextEditingController(),
      note = TextEditingController();
  final selected = <String, PublicUserIdentity>{};
  final groupId = CommunityRepository.newId();
  List<Conversation> recent = [];
  List<UserProfile> connections = const [];
  String? next;
  Timer? debounce;
  Uint8List? groupPhoto;
  String? photoType;
  CommunityImage? uploaded;
  bool busy = false, picking = false, loadingRecent = false;
  double? progress;
  int generation = 0;
  String? operationId, destinationId;
  PublicUserIdentity? _meetingPeer;
  List<PublicUserIdentity> _meetingFriends = const [];
  DateTime? _meetingTime;
  bool get selectMultiple => widget.group || widget.invitation != null;
  bool get sendingContent =>
      widget.post != null ||
      widget.forward != null ||
      widget.campusPlace != null;
  bool get directPicker => !selectMultiple && !sendingContent;

  @override
  void initState() {
    super.initState();
    scope = MessagingScope.of(context, listen: false);
    members = MemberListViewModel(
      repository: scope.profiles,
      kind: MemberListKind.discover,
    );
    if (!widget.meetup) unawaited(members.load(refresh: true));
    if (!selectMultiple) unawaited(_recent());
  }

  Future<void> _recent({bool more = false}) async {
    if (more && (loadingRecent || next == null)) return;
    final current = ++generation;
    setState(() => loadingRecent = true);
    try {
      final query = search.text.trim();
      if (widget.meetup) {
        final result = await scope.session.repository.object(
          'campus/audience',
          query: {'q': query},
        );
        if (mounted && current == generation) {
          setState(() {
            _meetingFriends = [
              for (final row
                  in (result['members'] as List).cast<CommunityJson>())
                if (row['mutual'] == true)
                  PublicUserIdentity.fromJson(row['member']),
            ];
            _meetingPeer ??= _meetingFriends
                .where((friend) => friend.id == widget.campusPeer)
                .firstOrNull;
          });
        }
        return;
      }
      final contacts = directPicker && !more ? _connections(query) : null;
      final page = await scope.session.repository.conversations(
        search: query,
        cursor: more ? next : null,
        kind: directPicker ? 'direct' : null,
      );
      final priority = await contacts;

      if (mounted && current == generation) {
        setState(() {
          recent = [
            if (more) ...recent,
            ...page.items.where(
              (row) => directPicker || row.canWrite && !row.pending,
            ),
          ];
          next = page.next;
          if (priority != null) connections = priority;
        });
      }
    } catch (e) {
      if (mounted && current == generation) {
        communityFeedback(context, e.toString());
      }
    } finally {
      if (mounted && current == generation) {
        setState(() => loadingRecent = false);
      }
    }
  }

  Future<List<UserProfile>> _connections(String query) async {
    final profiles = scope.profiles;
    final user = profiles.currentUserId;
    if (user == null) return const [];
    final pages = await Future.wait([
      for (final kind in [MemberListKind.followers, MemberListKind.following])
        profiles
            .members(kind: kind, userId: user, search: query)
            .then((page) => page.items, onError: (Object _) => <UserProfile>[]),
    ]);
    return pages.expand((items) => items).toList();
  }

  Future<void> _photo() async {
    if (picking || busy) return;
    setState(() => picking = true);
    await communityCommand(context, () async {
      final photo = await pickConversationPhoto();
      if (!mounted || photo == null) return;
      setState(() {
        groupPhoto = photo.bytes;
        photoType = photo.mime;
        uploaded = null;
      });
    });
    if (mounted) setState(() => picking = false);
  }

  Future<void> choose({String? member, String? thread}) async {
    if (busy) return;
    setState(() => busy = true);
    final repo = scope.session.repository;
    try {
      final id = thread ?? await repo.direct(member!);
      if (!mounted) return;
      if (!sendingContent) {
        context.pushReplacement('/messages/$id');
        return;
      }
      if (destinationId != id) operationId = null;
      destinationId = id;
      final operation = operationId ??= CommunityRepository.newId();
      await repo.object(
        'conversations/$id/messages/$operation',
        method: 'PUT',
        data: {
          'text': note.text.trim(),
          'referenceId': widget.post,
          if (widget.post != null) 'referenceKind': 'post',
          'forwardId': widget.forward,
          if (widget.campusPlace case final place?)
            'campus': {
              'placeId': place,
              'kind': widget.meetup ? 'meetup' : 'place',
              if (_meetingTime != null)
                'time': _meetingTime!.toUtc().toIso8601String(),
            },
        },
      );
      if (!mounted) return;
      communityFeedback(context, 'Sent');
      context.pop();
    } catch (e) {
      if (mounted) communityFeedback(context, e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> finish() async {
    if (busy || picking) return;
    if (widget.group && title.text.trim().length < 2) {
      communityFeedback(context, 'Give the group a name.');
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => busy = true);
    await communityCommand(context, () async {
      final repo = scope.session.repository;
      if (widget.invitation case final id?) {
        await repo.object(
          'groups/$id/invitations',
          method: 'PUT',
          data: {'members': selected.keys.toList()},
        );
        if (mounted) context.pop();
        return;
      }
      if (groupPhoto != null) {
        uploaded ??= await repo.media.upload(groupPhoto!, photoType!, (value) {
          if (mounted) setState(() => progress = value);
        });
      }
      await repo.object(
        'groups/$groupId',
        method: 'PUT',
        data: {
          'title': title.text.trim(),
          'description': description.text.trim(),
          'image': uploaded?.id,
          'members': selected.keys.toList(),
        },
      );
      if (mounted) context.pushReplacement('/messages/$groupId');
    });
    if (mounted) {
      setState(() {
        busy = false;
        progress = null;
      });
    }
  }

  @override
  void dispose() {
    debounce?.cancel();
    members.dispose();
    search.dispose();
    title.dispose();
    description.dispose();
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppScreenHeader(
        title: widget.group
            ? 'New private group'
            : widget.invitation != null
            ? 'Invite members'
            : widget.post != null
            ? 'Send post'
            : widget.forward != null
            ? 'Forward message'
            : widget.meetup
            ? 'Meet up on campus'
            : widget.campusPlace != null
            ? 'Share campus place'
            : 'New message',
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ListenableBuilder(
              listenable: members,
              builder: (context, _) => ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
                children: [
                  if (widget.group)
                    GroupIdentityFields(
                      title: title,
                      description: description,
                      photo: groupPhoto,
                      onPhoto: busy || picking ? null : _photo,
                      picking: picking,
                      enabled: !busy,
                    ),
                  if (widget.campusName case final name?)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.place_outlined),
                      title: Text(name),
                      subtitle: Text(
                        widget.meetup ? 'Meeting point' : 'Campus destination',
                      ),
                    ),
                  if (widget.meetup)
                    CampusMeetingFields(
                      note: note,
                      time: _meetingTime,
                      enabled: !busy,
                      onChange: () => operationId = null,
                      onTime: (time) => setState(() {
                        _meetingTime = time;
                        operationId = null;
                      }),
                    )
                  else if (widget.post != null || widget.campusPlace != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: TextField(
                        controller: note,
                        enabled: !busy,
                        maxLength: 4000,
                        minLines: 1,
                        maxLines: 4,
                        onChanged: (_) => operationId = null,
                        decoration: const InputDecoration(
                          labelText: 'Add a message',
                          counterText: '',
                          prefixIcon: Icon(Icons.notes_rounded),
                        ),
                      ),
                    ),
                  MessagingSearch(
                    controller: search,
                    label: sendingContent
                        ? 'Find a chat or member'
                        : 'Search members',
                    onChanged: (value) {
                      if (!widget.meetup) members.searchChanged(value);
                      if (!selectMultiple) {
                        debounce?.cancel();
                        generation++;
                        setState(() {
                          recent = [];
                          connections = const [];
                          _meetingFriends = const [];
                          next = null;
                          loadingRecent = true;
                        });
                        debounce = Timer(
                          const Duration(milliseconds: 320),
                          () => unawaited(_recent()),
                        );
                      }
                    },
                  ),
                  if (selectMultiple && selected.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Wrap(
                        spacing: 6,
                        children: [
                          for (final person in selected.values)
                            InputChip(
                              label: Text(person.displayName),
                              onDeleted: busy
                                  ? null
                                  : () => setState(
                                      () => selected.remove(person.id),
                                    ),
                            ),
                        ],
                      ),
                    ),
                  if (busy || loadingRecent)
                    InlineProgress(
                      busy ? 'Sharing?' : 'Loading conversations…',
                      value: progress,
                    ),
                  if (widget.meetup) ...[
                    const RecipientSection(title: 'Choose a mutual friend'),
                    if (!loadingRecent && _meetingFriends.isEmpty)
                      const ContentState(
                        title: 'No matching friends',
                        message: 'Try another name or username.',
                        compact: true,
                      ),
                    for (final friend in _meetingFriends)
                      RecipientRow(
                        member: friend,
                        selectable: true,
                        selected: friend.id == _meetingPeer?.id,
                        onTap: busy
                            ? null
                            : () => setState(() => _meetingPeer = friend),
                      ),
                  ] else ...[
                    if (!selectMultiple && recent.isNotEmpty) ...[
                      RecipientSection(
                        title: directPicker
                            ? 'Recent contacts'
                            : 'Conversations',
                      ),
                      for (final thread in recent)
                        ConversationRow(
                          thread: thread,
                          onTap: busy ? null : () => choose(thread: thread.id),
                        ),
                      if (next != null)
                        TextButton(
                          onPressed: () => _recent(more: true),
                          child: const Text('More conversations'),
                        ),
                    ],
                    if (directPicker) ...[
                      if (connections.any(
                        (person) => !recent.any(
                          (thread) => thread.peer?.id == person.identity.id,
                        ),
                      )) ...[
                        const RecipientSection(title: 'Your connections'),
                        for (final identity in {
                          for (final row in connections)
                            if (!recent.any(
                              (thread) => thread.peer?.id == row.identity.id,
                            ))
                              row.identity.id: row.identity,
                        }.values)
                          RecipientRow(
                            member: identity,
                            selectable: false,
                            selected: false,
                            onTap: busy
                                ? null
                                : () => choose(member: identity.id),
                          ),
                      ],
                      const RecipientSection(title: 'University members'),
                    ] else
                      const RecipientSection(title: 'Members'),
                    if ((members.loading || members.searching) &&
                        (members.items.isEmpty ||
                            members.search != members.currentSearch))
                      const MessagingSkeleton(),
                    if (members.error != null)
                      ContentState(
                        title: 'Members unavailable',
                        message: members.error ?? 'Search for another member.',
                        onRetry: () => members.load(refresh: true),
                        compact: true,
                      ),
                    if (!members.loading &&
                        !members.searching &&
                        members.error == null &&
                        members.items.isEmpty)
                      const ContentState(
                        title: 'No matching members',
                        message: 'Try a different name or username.',
                        icon: Icons.person_search_outlined,
                        compact: true,
                      ),
                    if (!members.searching ||
                        members.search.trim() == members.currentSearch)
                      for (final row in members.items.where(
                        (row) =>
                            !row.isSelf &&
                            (!directPicker ||
                                !connections.any(
                                      (person) =>
                                          person.identity.id == row.identity.id,
                                    ) &&
                                    !recent.any(
                                      (thread) =>
                                          thread.peer?.id == row.identity.id,
                                    )),
                      ))
                        RecipientRow(
                          member: row.identity,
                          selectable: selectMultiple,
                          selected: selected.containsKey(row.identity.id),
                          onTap: busy
                              ? null
                              : () {
                                  if (!selectMultiple) {
                                    unawaited(choose(member: row.identity.id));
                                    return;
                                  }
                                  setState(() {
                                    if (selected.containsKey(row.identity.id)) {
                                      selected.remove(row.identity.id);
                                    } else if (selected.length < 49) {
                                      selected[row.identity.id] = row.identity;
                                    }
                                  });
                                },
                        ),
                    if (members.hasMore)
                      TextButton(
                        onPressed: members.loading ? null : members.load,
                        child: const Text('More members'),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: widget.meetup
          ? SafeArea(
              minimum: const EdgeInsets.fromLTRB(16, 5, 16, 10),
              child: FilledButton(
                onPressed: busy || _meetingPeer == null
                    ? null
                    : () => choose(member: _meetingPeer!.id),
                child: Text(
                  _meetingPeer == null
                      ? 'Send invitation'
                      : 'Invite ${_meetingPeer!.displayName}',
                ),
              ),
            )
          : selectMultiple
          ? SafeArea(
              minimum: const EdgeInsets.fromLTRB(16, 5, 16, 10),
              child: FilledButton(
                onPressed:
                    busy || picking || (!widget.group && selected.isEmpty)
                    ? null
                    : finish,
                child: Text(
                  busy
                      ? 'Working…'
                      : widget.group
                      ? 'Create group'
                      : 'Send invitations',
                ),
              ),
            )
          : null,
    );
  }
}

class RecipientSection extends StatelessWidget {
  const RecipientSection({super.key, required this.title});
  final String title;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 13, 4, 6),
    child: Semantics(
      header: true,
      child: Text(title, style: Theme.of(context).textTheme.titleSmall),
    ),
  );
}

class RecipientRow extends StatelessWidget {
  const RecipientRow({
    super.key,
    required this.member,
    required this.onTap,
    required this.selectable,
    required this.selected,
  });
  final PublicUserIdentity member;
  final VoidCallback? onTap;
  final bool selectable, selected;
  @override
  Widget build(BuildContext context) => ListTile(
    leading: MemberAvatar(
      identity: member,
      loadAvatar: MessagingScope.of(context, listen: false).profiles.avatar,
      size: 42,
    ),
    title: Text(member.displayName),
    subtitle: Text('@${member.username}'),
    contentPadding: const EdgeInsets.symmetric(horizontal: 6),
    trailing: selectable
        ? Icon(
            selected ? Icons.check_circle_rounded : Icons.circle_outlined,
            color: Theme.of(context).colorScheme.primary,
          )
        : const Icon(Icons.chevron_right_rounded),
    selected: selected,
    onTap: onTap,
  );
}

class GroupIdentityFields extends StatelessWidget {
  const GroupIdentityFields({
    super.key,
    required this.title,
    required this.description,
    required this.photo,
    required this.onPhoto,
    this.picking = false,
    this.enabled = true,
  });
  final TextEditingController title, description;
  final Uint8List? photo;
  final VoidCallback? onPhoto;
  final bool picking, enabled;
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ConversationPhotoPicker(
          subject: 'group',
          icon: Icons.groups_outlined,
          photo: photo,
          loading: picking,
          onPressed: onPhoto,
        ),
        const SizedBox(height: 20),
        TextField(
          controller: title,
          enabled: enabled,
          textInputAction: TextInputAction.next,
          maxLength: 80,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Group name',
            counterText: '',
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: description,
          enabled: enabled,
          maxLength: 420,
          minLines: 1,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Description',
            counterText: '',
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}
