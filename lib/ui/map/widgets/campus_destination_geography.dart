import 'package:flutter/material.dart';

import '../../../domain/models/campus/campus_data.dart';

class CampusDestinationGeography extends StatelessWidget {
  const CampusDestinationGeography({super.key, required this.destination});

  final CampusDestination destination;

  @override
  Widget build(BuildContext context) {
    final source = switch (destination.verification) {
      'image_checked' || 'visible_surface_2025' => '2025 aerial imagery',
      'visible_roof_2024' => '2024 aerial imagery',
      'plan_derived' => '2020 campus plan',
      'position_approximate' => 'Approximate location',
      _ => null,
    };
    final height = destination.heightMetres;
    if (source == null && height == null) return const SizedBox.shrink();
    final details = [
      if (height != null) 'Approx. ${height.toStringAsFixed(1)} m high',
      ?source,
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        details.join(' · '),
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    );
  }
}
