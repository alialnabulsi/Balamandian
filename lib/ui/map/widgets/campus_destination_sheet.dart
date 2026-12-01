import 'package:flutter/material.dart';

import '../../../domain/models/campus/campus_data.dart';

class CampusDestinationSheet extends StatelessWidget {
  const CampusDestinationSheet({
    super.key,
    required this.destination,
    required this.onDirections,
  });

  final CampusDestination destination;
  final VoidCallback onDirections;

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
    ],
  );
}
