import 'package:flutter/material.dart';

import '../../core/ui/app_surface.dart';
import '../../core/ui/form_message.dart';
import '../../core/ui/measure_size.dart';
import '../view_models/campus_map_view_model.dart';
import 'campus_panel.dart';
import 'campus_destination_sheet.dart';
import 'campus_explore_card.dart';
import 'campus_route_planner.dart';
import 'campus_navigation_panel.dart';

class CampusContextPanel extends StatelessWidget {
  const CampusContextPanel({
    super.key,
    required this.model,
    required this.onHeight,
  });
  final CampusMapViewModel model;
  final ValueChanged<double> onHeight;

  @override
  Widget build(BuildContext context) {
    if (model.mode == CampusMapMode.planning || model.navigating) {
      return Align(
        alignment: Alignment.bottomCenter,
        child: MeasureSize(
          onChange: (size) => onHeight(size.height),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: AppSurface(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: model.navigating
                  ? CampusNavigationPanel(model: model)
                  : CampusRoutePlanner(model: model),
            ),
          ),
        ),
      );
    }
    final selected = model.mode == CampusMapMode.selected;
    return CampusPanel(
      key: ValueKey(model.mode),
      title: selected ? model.selected!.name : 'Al Koura campus',
      subtitle: selected ? '' : 'Explore Balamand',
      collapsed: !selected,
      onClose: model.closeContext,
      onHeight: onHeight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (model.error case final error?)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: FormMessage(error),
            ),
          if (selected)
            CampusDestinationSheet(
              destination: model.selected!,
              shareable: model.data?.fixture == false,
              onDirections: () => model.directions(requestLocation: true),
            )
          else
            CampusExploreCard(
              fixture: model.data!.fixture,
              routingAvailable: model.data!.routingAvailable,
              onBrowse: model.beginSearch,
            ),
        ],
      ),
    );
  }
}
