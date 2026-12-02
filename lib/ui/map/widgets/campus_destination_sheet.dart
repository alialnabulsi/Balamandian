import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../domain/models/campus/campus_data.dart';
import '../../messaging/widgets/messaging_scope.dart';

class CampusDestinationSheet extends StatelessWidget {
  const CampusDestinationSheet({
    super.key,
    required this.destination,
    required this.onDirections,
    this.shareable = false,
  });

  final CampusDestination destination;
  final VoidCallback onDirections;
  final bool shareable;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (destination.description case final description?) ...[
        Text(description),
        const SizedBox(height: 12),
      ],
      FilledButton.icon(
        onPressed: onDirections,
        icon: const Icon(Icons.directions_walk),
        label: const Text('Directions'),
      ),
      if (shareable && MessagingScope.maybeOf(context, listen: false) != null)
        Wrap(
          spacing: 8,
          children: [
            TextButton.icon(
              onPressed: () =>
                  context.push('/messages/campus/${destination.id}'),
              icon: const Icon(Icons.ios_share_rounded),
              label: const Text('Share'),
            ),
            TextButton.icon(
              onPressed: () =>
                  context.push('/messages/campus/${destination.id}?meetup=1'),
              icon: const Icon(Icons.event_available_outlined),
              label: const Text('Meet up'),
            ),
          ],
        ),
    ],
  );
}
