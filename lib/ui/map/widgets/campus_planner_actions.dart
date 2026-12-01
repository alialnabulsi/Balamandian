import 'package:flutter/material.dart';

import '../../core/ui/buttons/async_action_button.dart';
import '../view_models/campus_map_view_model.dart';

class CampusPlannerActions extends StatelessWidget {
  const CampusPlannerActions({super.key, required this.model});
  final CampusMapViewModel model;

  @override
  Widget build(BuildContext context) {
    if (model.confirmCurrentOrigin) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('You are away from the selected start.'),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: model.useCurrentLocationForNavigation,
            child: const Text('Route from your location'),
          ),
        ],
      );
    }
    return AsyncActionButton(
      label: 'Start navigation',
      runningLabel: 'Finding your location…',
      running: model.startingNavigation,
      onPressed: model.canStartLive ? model.beginNavigation : null,
    );
  }
}
