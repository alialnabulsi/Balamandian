import 'package:flutter/material.dart';

import '../view_models/campus_map_view_model.dart';

class CampusSimulationControls extends StatelessWidget {
  const CampusSimulationControls({super.key, required this.model});
  final CampusMapViewModel model;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      TextButton.icon(
        onPressed: model.pauseSimulation,
        icon: Icon(model.simulationPaused ? Icons.play_arrow : Icons.pause),
        label: Text(model.simulationPaused ? 'Resume' : 'Pause'),
      ),
      for (final speed in [1.0, 2.0, 4.0])
        ChoiceChip(
          label: Text('${speed.toInt()}×'),
          selected: model.simulationSpeed == speed,
          onSelected: (_) => model.simulationSpeedTo(speed),
        ),
    ],
  );
}
