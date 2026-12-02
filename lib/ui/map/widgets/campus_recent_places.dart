import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/ui/app_surface.dart';
import '../view_models/campus_map_view_model.dart';

class CampusRecentPlaces extends StatelessWidget {
  const CampusRecentPlaces({super.key, required this.model});

  final CampusMapViewModel model;

  @override
  Widget build(BuildContext context) {
    final destinations = model.data!.destinations;
    return AppSurface(
      padding: EdgeInsets.zero,
      child: Material(
        type: MaterialType.transparency,
        child: ListView(
          shrinkWrap: true,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            ListTile(
              title: Text(
                'Recent places and routes',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              trailing: TextButton(
                onPressed: model.recents.clear,
                child: const Text('Clear all'),
              ),
            ),
            for (final entry in model.recents.entries)
              if (destinations[entry.place] case final place?)
                ListTile(
                  leading: Icon(
                    entry.gps || entry.from != null
                        ? Icons.directions_walk
                        : Icons.history_rounded,
                  ),
                  title: Text(place.name),
                  subtitle: Text(
                    entry.gps
                        ? 'From your location'
                        : destinations[entry.from]?.name ?? place.category,
                  ),
                  trailing: IconButton(
                    tooltip: 'Remove ${place.name} from recents',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => model.recents.remove(entry),
                  ),
                  onTap: () {
                    FocusManager.instance.primaryFocus?.unfocus();
                    unawaited(
                      model.openPlace(
                        place.id,
                        directionsRequested: entry.gps || entry.from != null,
                        from: entry.from,
                        gps: entry.gps,
                      ),
                    );
                  },
                ),
          ],
        ),
      ),
    );
  }
}
