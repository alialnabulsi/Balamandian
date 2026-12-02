import 'package:flutter/material.dart';

import '../../../domain/models/campus/campus_data.dart';
import 'campus_destination_row.dart';

enum CampusEndpointAction { place, location, map }

typedef CampusEndpointChoice = ({
  CampusEndpointAction action,
  CampusDestination? place,
});

class CampusEndpointPicker extends StatefulWidget {
  const CampusEndpointPicker({
    super.key,
    required this.origin,
    required this.search,
    required this.placeReference,
  });

  final bool origin;
  final List<CampusDestination> Function(String) search;
  final String? Function(CampusDestination) placeReference;

  @override
  State<CampusEndpointPicker> createState() => _CampusEndpointPickerState();
}

class _CampusEndpointPickerState extends State<CampusEndpointPicker> {
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final places = widget.search(_query);
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SizedBox(
        height: (media.size.height - media.viewInsets.bottom) * .82,
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: TextField(
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  onChanged: (value) => setState(() => _query = value),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    labelText: widget.origin
                        ? 'Search for a starting place'
                        : 'Search for a destination',
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    if (widget.origin && _query.trim().isEmpty) ...[
                      ListTile(
                        leading: const Icon(Icons.my_location),
                        title: const Text('Your location'),
                        onTap: () => Navigator.pop<CampusEndpointChoice>(
                          context,
                          (action: CampusEndpointAction.location, place: null),
                        ),
                      ),
                      ListTile(
                        leading: const Icon(Icons.pin_drop_outlined),
                        title: const Text('Choose on map'),
                        onTap: () => Navigator.pop<CampusEndpointChoice>(
                          context,
                          (action: CampusEndpointAction.map, place: null),
                        ),
                      ),
                    ],
                    if (places.isEmpty)
                      const ListTile(title: Text('No campus places found')),
                    for (final place in places)
                      CampusDestinationRow(
                        destination: place,
                        reference: widget.placeReference(place),
                        onSelected: () => Navigator.pop<CampusEndpointChoice>(
                          context,
                          (action: CampusEndpointAction.place, place: place),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
