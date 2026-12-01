import 'package:flutter/material.dart';

import '../view_models/campus_map_view_model.dart';

class CampusRouteChoices extends StatelessWidget {
  const CampusRouteChoices({super.key, required this.model});

  final CampusMapViewModel model;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    children: [
      for (final (index, route) in model.routeOptions.indexed)
        ChoiceChip(
          label: Text(
            '${index == 0 ? 'Suggested' : 'Alternative $index'} · ${route.distance.round()} m',
          ),
          selected: route == model.plannedRoute,
          onSelected: (selected) {
            if (selected) model.chooseRoute(route);
          },
        ),
    ],
  );
}
