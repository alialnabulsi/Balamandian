import 'package:flutter/material.dart';

import '../../core/ui/buttons/app_icon_button.dart';
import '../view_models/campus_map_view_model.dart';
import 'campus_route_summary.dart';
import 'campus_simulation_controls.dart';

class CampusNavigationPanel extends StatelessWidget {
  const CampusNavigationPanel({super.key, required this.model});
  final CampusMapViewModel model;

  @override
  Widget build(BuildContext context) {
    final progress = model.progress!;
    final arrived = model.mode == CampusMapMode.arrived;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!arrived)
          CampusRouteSummary(
            distance: progress.remaining,
            seconds: progress.remainingSeconds,
          ),
        if (model.error case final error?)
          Text(error, style: Theme.of(context).textTheme.bodySmall),
        if (model.simulated && !arrived) CampusSimulationControls(model: model),
        const SizedBox(height: 8),
        Row(
          children: [
            AppIconButton(
              tooltip: 'Recenter',
              icon: Icons.my_location,
              onPressed: model.recenter,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.tonal(
                onPressed: model.endNavigation,
                child: Text(arrived ? 'Done' : 'End navigation'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
