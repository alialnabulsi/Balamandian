import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../domain/models/messaging.dart';
import '../../community/widgets/community_actions.dart';
import 'messaging_scope.dart';

class CampusMessageCard extends StatefulWidget {
  const CampusMessageCard({
    super.key,
    required this.content,
    required this.threadId,
    required this.messageId,
    required this.mine,
  });
  final CampusMessageContent content;
  final String threadId, messageId;
  final bool mine;

  @override
  State<CampusMessageCard> createState() => _CampusMessageCardState();
}

class _CampusMessageCardState extends State<CampusMessageCard> {
  bool _busy = false;
  String? _state;

  void _open({required bool directions}) => context.go(
    Uri(
      path: '/map',
      queryParameters: {
        'place': widget.content.placeId,
        'request': DateTime.now().microsecondsSinceEpoch.toString(),
        if (directions) 'directions': '1',
      },
    ).toString(),
  );

  Future<void> _respond(String action) async {
    setState(() => _busy = true);
    final repository = MessagingScope.of(
      context,
      listen: false,
    ).session.repository;
    await communityCommand(context, () async {
      final result = await repository.object(
        'conversations/${widget.threadId}/messages/${widget.messageId}/meetup',
        method: 'PATCH',
        data: {'action': action},
      );
      if (mounted) setState(() => _state = result['state'] as String);
    });
    if (mounted) setState(() => _busy = false);
  }

  @override
  void didUpdateWidget(covariant CampusMessageCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.content.state != widget.content.state ||
        oldWidget.messageId != widget.messageId) {
      _state = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), content = widget.content;
    final state = _state ?? content.state;
    final status = switch (state) {
      'pending' => 'Awaiting reply',
      'accepted' => 'Accepted',
      'declined' => 'Declined',
      'canceled' => 'Canceled',
      _ => null,
    };
    final icon = content.meetup
        ? Icons.event_available_outlined
        : switch (content.category.toLowerCase()) {
            'library' => Icons.local_library_outlined,
            'sports' => Icons.sports_soccer_outlined,
            'parking' => Icons.local_parking_rounded,
            _ => Icons.place_outlined,
          };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: theme.colorScheme.primary, size: 22),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      content.meetup ? 'Campus meetup' : content.category,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    Text(content.name, style: theme.textTheme.titleSmall),
                    if (content.time case final time?)
                      Text(
                        DateFormat.MMMd().add_jm().format(time),
                        style: theme.textTheme.bodySmall,
                      ),
                    if (status != null)
                      Text(status, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          if (content.meetup &&
              (state == 'pending' || state == 'accepted' && widget.mine))
            Wrap(
              spacing: 4,
              children: [
                if (widget.mine)
                  TextButton(
                    onPressed: _busy ? null : () => _respond('canceled'),
                    child: const Text('Cancel invitation'),
                  )
                else ...[
                  FilledButton(
                    onPressed: _busy ? null : () => _respond('accepted'),
                    child: const Text('Accept'),
                  ),
                  TextButton(
                    onPressed: _busy ? null : () => _respond('declined'),
                    child: const Text('Decline'),
                  ),
                ],
              ],
            ),
          Wrap(
            spacing: 4,
            children: [
              TextButton(
                onPressed: () => _open(directions: false),
                child: const Text('Open on map'),
              ),
              TextButton(
                onPressed: () => _open(directions: true),
                child: const Text('Get directions'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
