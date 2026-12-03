import 'package:flutter/material.dart';

import '../../core/ui/loading/inline_progress.dart';

import '../../../domain/models/calling.dart';
import '../../../domain/models/community.dart';
import '../../../domain/models/messaging.dart';
import '../../core/ui/avatars/member_avatar.dart';
import '../view_models/calling_session.dart';
import 'messaging_scope.dart';

class VoiceOutputSheet extends StatefulWidget {
  const VoiceOutputSheet({super.key, required this.calls});

  final CallingSession calls;

  @override
  State<VoiceOutputSheet> createState() => _VoiceOutputSheetState();
}

class _VoiceOutputSheetState extends State<VoiceOutputSheet> {
  late final _routes = _loadRoutes();
  bool _switching = false;
  String? _error;

  Future<(List<VoiceAudioRoute>, String?)> _loadRoutes() async {
    final devices = await widget.calls.audioOutputs;
    final selected = await widget.calls.selectedOutput;
    return (devices, selected);
  }

  Future<void> _select(String id) async {
    setState(() {
      _switching = true;
      _error = null;
    });
    try {
      await widget.calls.output(id);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          _switching = false;
          _error = 'Could not switch audio output. Try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _routes,
    builder: (context, snapshot) {
      final (devices, selected) =
          snapshot.data ?? (const <VoiceAudioRoute>[], null);
      return VoiceSheetContent(
        title: 'Audio output',
        children: [
          if (_switching || snapshot.connectionState != ConnectionState.done)
            const InlineProgress('Updating audio devices…'),
          if (snapshot.hasError)
            const ListTile(title: Text('Audio outputs are unavailable.'))
          else if (snapshot.hasData && devices.isEmpty)
            const ListTile(
              title: Text('No switchable audio outputs are available.'),
            ),
          for (final device in devices)
            ListTile(
              enabled: !_switching,
              leading: Icon(switch (device.kind) {
                'speaker' => Icons.volume_up_outlined,
                'earpiece' => Icons.phone_in_talk_outlined,
                'bluetooth' => Icons.bluetooth_audio_rounded,
                _ => Icons.headset_outlined,
              }),
              title: Text(switch (device.kind) {
                'speaker' => 'Speaker',
                'earpiece' => 'Earpiece',
                _ when device.label.isNotEmpty => device.label,
                _ => 'Audio device',
              }),
              selected: selected == device.id,
              trailing: selected == device.id
                  ? const Icon(Icons.check_rounded, semanticLabel: 'Selected')
                  : null,
              onTap: _switching ? null : () => _select(device.id),
            ),
          if (_error != null) ListTile(title: Text(_error!)),
        ],
      );
    },
  );
}

class VoiceInviteSheet extends StatefulWidget {
  const VoiceInviteSheet({
    super.key,
    required this.calls,
    required this.thread,
  });

  final CallingSession calls;
  final String thread;

  @override
  State<VoiceInviteSheet> createState() => _VoiceInviteSheetState();
}

class _VoiceInviteSheetState extends State<VoiceInviteSheet> {
  late final _members = widget.calls.repository.members(widget.thread);
  final _selection = <String>{};
  bool _sending = false;
  String? _error;

  Future<void> _invite(List<String> ids) async {
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await widget.calls.invite(ids);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _sending = false;
          _error = error is CommunityFailure
              ? error.message
              : 'Could not send invitations. Try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<ChatMember>>(
    future: _members,
    builder: (context, snapshot) => ListenableBuilder(
      listenable: widget.calls,
      builder: (context, _) {
        final excluded = {
          widget.calls.user,
          ...widget.calls.peers.map((peer) => peer.id),
        };
        final available = (snapshot.data ?? const <ChatMember>[])
            .where(
              (member) =>
                  member.state == 'active' &&
                  !excluded.contains(member.identity.id),
            )
            .toList();
        final ids = [
          for (final member in available)
            if (_selection.contains(member.identity.id)) member.identity.id,
        ];
        final photos = MessagingScope.of(
          context,
          listen: false,
        ).profiles.avatar;
        return VoiceSheetContent(
          title: 'Invite to call',
          children: [
            if (snapshot.connectionState != ConnectionState.done)
              const InlineProgress('Loading members…')
            else if (snapshot.hasError)
              const ListTile(
                title: Text('Could not load conversation members.'),
              )
            else if (available.isEmpty)
              const ListTile(title: Text('No members are available to invite.'))
            else ...[
              for (final member in available)
                CheckboxListTile(
                  secondary: MemberAvatar(
                    identity: member.identity,
                    loadAvatar: photos,
                    size: 40,
                  ),
                  title: Text(member.identity.displayName),
                  value: ids.contains(member.identity.id),
                  onChanged:
                      _sending ||
                          (ids.length >= 3 && !ids.contains(member.identity.id))
                      ? null
                      : (selected) => setState(() {
                          _selection.retainAll(ids);
                          if (selected == true) {
                            _selection.add(member.identity.id);
                          } else {
                            _selection.remove(member.identity.id);
                          }
                        }),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: FilledButton(
                  onPressed: ids.isEmpty || _sending
                      ? null
                      : () => _invite(ids),
                  child: Text(_sending ? 'Sending…' : 'Send invitations'),
                ),
              ),
            ],
            if (_error != null) ListTile(title: Text(_error!)),
          ],
        );
      },
    ),
  );
}

class VoiceSheetContent extends StatelessWidget {
  const VoiceSheetContent({
    super.key,
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        ...children,
      ],
    ),
  );
}
