import 'package:flutter/material.dart';

import '../view_models/campus_map_view_model.dart';
import 'campus_category_filters.dart';
import 'campus_friends_sheet.dart';
import 'campus_search_bar.dart';
import 'campus_next_instruction.dart';
import 'campus_planner_endpoints.dart';

class CampusMapHeader extends StatelessWidget {
  const CampusMapHeader({
    super.key,
    required this.model,
    required this.showMapLoading,
  });
  final CampusMapViewModel model;
  final bool showMapLoading;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      if (model.mode == CampusMapMode.planning)
        CampusPlannerEndpoints(model: model)
      else if (model.navigating)
        CampusNextInstruction(model: model)
      else
        Row(
          children: [
            Expanded(
              child: CampusSearchBar(
                query: model.searching ? model.query : '',
                searching: model.searching,
                onChanged: model.searchFor,
                onFocus: model.beginSearch,
                onCancel: model.cancelSearch,
              ),
            ),
            if (!model.searching &&
                model.friends != null &&
                model.data?.fixture == false) ...[
              const SizedBox(width: 8),
              CampusFriendsControl(map: model),
            ],
          ],
        ),
      if (model.searching && model.categories.length > 1) ...[
        const SizedBox(height: 4),
        CampusCategoryFilters(
          categories: model.categories,
          selected: model.queryCategory,
          onSelected: model.category,
        ),
      ],
      if (model.demoMode)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              model.simulated ? 'Demo · Simulated location' : 'Demo mode',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                backgroundColor: Theme.of(context).colorScheme.surface,
              ),
            ),
          ),
        ),
      if (showMapLoading)
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: LinearProgressIndicator(
            minHeight: 2,
            semanticsLabel: 'Loading map',
          ),
        ),
    ],
  );
}
