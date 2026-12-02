import 'package:flutter/material.dart';

import '../../core/ui/app_surface.dart';
import '../../core/ui/buttons/app_icon_button.dart';
import '../view_models/campus_map_view_model.dart';
import 'campus_endpoint_picker.dart';

class CampusPlannerEndpoints extends StatelessWidget {
  const CampusPlannerEndpoints({super.key, required this.model});

  final CampusMapViewModel model;

  @override
  Widget build(BuildContext context) => AppSurface(
    padding: const EdgeInsets.fromLTRB(8, 4, 4, 4),
    child: Row(
      children: [
        Expanded(
          child: Column(
            children: [
              _EndpointButton(
                label: 'From',
                value: model.startLabel,
                icon: model.usingGps ? Icons.my_location : Icons.trip_origin,
                onPressed: () => _pick(context, origin: true),
              ),
              const Divider(height: 1, indent: 44),
              _EndpointButton(
                label: 'To',
                value: model.selected!.name,
                icon: Icons.place_outlined,
                onPressed: () => _pick(context, origin: false),
              ),
            ],
          ),
        ),
        Column(
          children: [
            AppIconButton(
              tooltip: 'Close directions',
              icon: Icons.close,
              onPressed: model.closePlanning,
            ),
            AppIconButton(
              tooltip: 'Swap start and destination',
              icon: Icons.swap_vert,
              onPressed: model.canSwap ? model.swap : null,
            ),
          ],
        ),
      ],
    ),
  );

  Future<void> _pick(BuildContext context, {required bool origin}) async {
    final choice = await showModalBottomSheet<CampusEndpointChoice>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => CampusEndpointPicker(
        origin: origin,
        search: model.routePlaces,
        placeReference: model.placeReference,
      ),
    );
    if (!context.mounted ||
        choice == null ||
        model.mode != CampusMapMode.planning) {
      return;
    }
    switch (choice.action) {
      case CampusEndpointAction.location:
        await model.locate(asOrigin: true);
      case CampusEndpointAction.map:
        model.chooseMapOrigin();
      case CampusEndpointAction.place:
        if (origin) {
          model.startAtDestination(choice.place!);
        } else {
          await model.chooseRouteDestination(choice.place!);
        }
    }
  }
}

class _EndpointButton extends StatelessWidget {
  const _EndpointButton({
    required this.label,
    required this.value,
    required this.icon,
    required this.onPressed,
  });

  final String label, value;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$label, $value',
    excludeSemantics: true,
    button: true,
    onTap: onPressed,
    child: Material(
      type: MaterialType.transparency,
      child: ListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
        leading: Icon(icon, size: 19),
        title: Text(label, style: Theme.of(context).textTheme.labelMedium),
        subtitle: Text(
          value,
          style: Theme.of(context).textTheme.bodyMedium,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        onTap: onPressed,
      ),
    ),
  );
}
