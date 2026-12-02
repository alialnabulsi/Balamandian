import 'package:flutter/material.dart';

import '../../../domain/models/campus/navigation_fix.dart';
import '../../core/ui/app_surface.dart';
import '../view_models/campus_map_view_model.dart';

class CampusNextInstruction extends StatelessWidget {
  const CampusNextInstruction({super.key, required this.model});
  final CampusMapViewModel model;

  @override
  Widget build(BuildContext context) {
    final trip = model.progress!;
    final arrived = model.mode == CampusMapMode.arrived;
    final instruction = arrived
        ? 'Arrived at ${trip.route.arrivalLabel}'
        : model.calculating
        ? 'Finding a new route…'
        : !model.simulated && model.locationAccess != LocationAccess.ready
        ? 'Waiting for GPS'
        : trip.offRoute
        ? 'Return to the walking path'
        : trip.upcoming.instruction;
    final icon = arrived
        ? Icons.flag_outlined
        : instruction == 'Turn left'
        ? Icons.turn_left
        : instruction == 'Turn right'
        ? Icons.turn_right
        : Icons.directions_walk;
    return AppSurface(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Icon(icon, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!arrived &&
                      !trip.offRoute &&
                      instruction == trip.upcoming.instruction &&
                      trip.maneuverDistance > 3)
                    Text(
                      '${trip.maneuverDistance.round()} m',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  Text(
                    instruction,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
