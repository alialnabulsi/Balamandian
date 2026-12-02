import 'package:flutter/material.dart';

import '../../core/ui/form_message.dart';
import '../view_models/campus_map_view_model.dart';
import 'campus_planner_actions.dart';
import 'campus_route_choices.dart';
import 'campus_route_summary.dart';

class CampusRoutePlanner extends StatelessWidget {
  const CampusRoutePlanner({super.key, required this.model});
  final CampusMapViewModel model;

  @override
  Widget build(BuildContext context) {
    final route = model.plannedRoute;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (model.error case final error?) FormMessage(error),
        if (model.calculating)
          const LinearProgressIndicator(
            semanticsLabel: 'Finding walking route',
          ),
        if (route != null || model.directionsAvailable)
          Row(
            children: [
              Expanded(
                child: route == null
                    ? Text(
                        'Walking preferences',
                        style: Theme.of(context).textTheme.bodySmall,
                      )
                    : CampusRouteSummary(
                        distance: route.distance,
                        seconds: route.duration.inSeconds,
                      ),
              ),
              PopupMenuButton<bool>(
                tooltip: 'Walking preferences',
                onSelected: (stairs) {
                  if (stairs) {
                    model.stairs(!model.avoidStairs);
                  } else {
                    model.pedestrianPreference(!model.preferPedestrian);
                  }
                },
                itemBuilder: (_) => [
                  CheckedPopupMenuItem(
                    value: true,
                    checked: model.avoidStairs,
                    child: const Text('Avoid stairs'),
                  ),
                  CheckedPopupMenuItem(
                    value: false,
                    checked: model.preferPedestrian,
                    child: const Text('Prefer pedestrian paths'),
                  ),
                ],
              ),
            ],
          ),
        if (route != null) ...[
          if (model.routeOptions.length > 1) CampusRouteChoices(model: model),
          if (route.provisional)
            Text(
              'Route preview · Live guidance requires field verification.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          const SizedBox(height: 8),
          CampusPlannerActions(model: model),
        ] else if (model.error == null &&
            !model.calculating &&
            model.origin == null)
          Text(
            model.usingGps
                ? 'Choose a starting place or use your location.'
                : 'Press and hold a walking path to set your start.',
          ),
      ],
    );
  }
}
