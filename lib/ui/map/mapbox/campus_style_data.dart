import 'dart:math' as math;

import '../../../domain/models/campus/campus_data.dart';
import '../../../domain/models/campus/campus_route.dart';
import '../../../domain/models/campus/navigation_fix.dart';
import '../widgets/campus_map_tokens.dart';
import 'campus_cartography.dart';

/// Source construction is kept inspectable without a native renderer.
abstract final class CampusStyleData {
  static Json approvedBuildings(CampusData data) {
    final ids = (data.replacementAreas['features'] as List)
        .where((f) => f['properties']['approved'] == true)
        .map((f) => f['properties']['building_id'])
        .toSet();
    return featureCollection([
      for (final f in (data.buildings['features'] as List).cast<Json>())
        if (f['properties']['render'] == 'create' ||
            (f['properties']['render'] != 'preserve' &&
                ids.contains(f['properties']['building_id'])))
          {...f, 'id': f['properties']['id']},
    ]);
  }

  static Json clips(CampusData data) {
    final buildings = (approvedBuildings(data)['features'] as List)
        .map((f) => f['properties']['building_id'])
        .toSet();
    return featureCollection(
      (data.replacementAreas['features'] as List).cast<Json>().where(
        (f) =>
            f['properties']['approved'] == true &&
            buildings.contains(f['properties']['building_id']),
      ),
    );
  }

  static Json destinations(CampusData data) => featureCollection(
    data.destinations.values.map(
      (d) => pointFeature(d.point, {
        'id': d.id,
        'label': CampusCartography.label(d),
        'priority': data.fixture ? 0 : CampusCartography.priority(d),
      }),
    ),
  );
  static Json route(
    CampusRoute? route, {
    List<CampusRoute> alternatives = const [],
  }) => featureCollection([
    for (final other in alternatives)
      if (other.points.length >= 2)
        lineFeature(other.points, {'alternative': true}),
    if (route != null && route.points.length >= 2)
      lineFeature(route.points, {'alternative': false}),
  ]);
  static Json endpoints(CampusRoute? route) => featureCollection(
    route == null
        ? []
        : [
            pointFeature(route.start, {'kind': 'start'}),
            pointFeature(route.end, {'kind': 'destination'}),
          ],
  );
  static Json position(NavigationFix? fix, {required bool simulated}) =>
      featureCollection(
        fix == null
            ? []
            : [
                pointFeature(fix.point, {
                  'accuracy': fix.accuracy,
                  'heading': fix.heading ?? 0,
                  'simulated': simulated,
                  'latitude': fix.point.latitude,
                  'metres_per_pixel_z0':
                      78271.516964 *
                      math.cos(fix.point.latitude * math.pi / 180),
                }),
              ],
      );
  static List<Json> get overlayLayers => [
    {
      'id': 'campus-boundary-line',
      'type': 'line',
      'source': 'campus-boundary',
      'slot': 'middle',
      'paint': {
        'line-color': CampusMapTokens.start,
        'line-width': 2,
        'line-dasharray': [3, 2],
        'line-opacity': .7,
      },
    },
    {
      'id': 'campus-buildings',
      'type': 'fill-extrusion',
      'source': 'campus-buildings',
      'slot': 'middle',
      'layout': {'fill-extrusion-edge-radius': .2},
      'paint': {
        'fill-extrusion-height': ['get', 'height'],
        'fill-extrusion-base': ['get', 'base_height'],
        'fill-extrusion-base-alignment': 'terrain',
        'fill-extrusion-height-alignment': 'flat',
        'fill-extrusion-color': buildingColor,
        'fill-extrusion-opacity': 1,
        'fill-extrusion-cast-shadows': true,
        'fill-extrusion-vertical-gradient': true,
        'fill-extrusion-ambient-occlusion-intensity': .25,
        'fill-extrusion-emissive-strength': [
          'case',
          buildingSelected,
          [
            'interpolate',
            ['linear'],
            ['measure-light', 'brightness'],
            0,
            .52,
            .5,
            0,
          ],
          0,
        ],
      },
    },
    {
      'id': 'campus-route-alternatives',
      'type': 'line',
      'source': 'campus-route',
      'slot': 'top',
      'filter': _alternativeRoute,
      'layout': {'line-cap': 'round', 'line-join': 'round'},
      'paint': {
        'line-color': CampusMapTokens.route,
        'line-width': 3,
        'line-dasharray': [2, 1.5],
        'line-opacity': .65,
        'line-emissive-strength': 1,
      },
    },
    {
      'id': 'campus-route-casing',
      'type': 'line',
      'source': 'campus-route',
      'slot': 'top',
      'filter': ['!', _alternativeRoute],
      'layout': {'line-cap': 'round', 'line-join': 'round'},
      'paint': {
        'line-color': CampusMapTokens.casing,
        'line-width': 9,
        'line-emissive-strength': 1,
      },
    },
    {
      'id': 'campus-route-line',
      'type': 'line',
      'source': 'campus-route',
      'slot': 'top',
      'filter': ['!', _alternativeRoute],
      'layout': {'line-cap': 'round', 'line-join': 'round'},
      'paint': {
        'line-color': CampusMapTokens.route,
        'line-width': 5,
        'line-emissive-strength': 1,
      },
    },
    _destinations(selected: false),
    _destinations(selected: true),
    {
      'id': 'campus-route-endpoints',
      'type': 'circle',
      'source': 'campus-endpoints',
      'paint': {
        'circle-radius': 8,
        'circle-color': [
          'match',
          ['get', 'kind'],
          'start',
          CampusMapTokens.start,
          CampusMapTokens.selection,
        ],
        'circle-stroke-color': CampusMapTokens.casing,
        'circle-stroke-width': 3,
        'circle-emissive-strength': 1,
      },
    },
    {
      'id': 'campus-accuracy',
      'type': 'circle',
      'source': 'campus-position',
      'paint': {
        'circle-radius': [
          'interpolate',
          ['exponential', 2],
          ['zoom'],
          0,
          [
            '/',
            ['get', 'accuracy'],
            ['get', 'metres_per_pixel_z0'],
          ],
          24,
          [
            '*',
            [
              '/',
              ['get', 'accuracy'],
              ['get', 'metres_per_pixel_z0'],
            ],
            16777216,
          ],
        ],
        'circle-color': CampusMapTokens.route,
        'circle-opacity': .12,
        'circle-stroke-color': CampusMapTokens.route,
        'circle-stroke-width': 1,
      },
    },
    {
      'id': 'campus-position-dot',
      'type': 'circle',
      'source': 'campus-position',
      'paint': {
        'circle-radius': 7,
        'circle-color': [
          'case',
          ['get', 'simulated'],
          CampusMapTokens.simulation,
          CampusMapTokens.route,
        ],
        'circle-stroke-color': CampusMapTokens.casing,
        'circle-stroke-width': 3,
        'circle-emissive-strength': 1,
      },
    },
  ];

  static const _alternativeRoute = [
    '==',
    ['get', 'alternative'],
    true,
  ];

  static const destinationsLayer = 'campus-destination-dots';
  static const selectedDestinationLayer = 'campus-destination-selected-pin';

  static Json _destinations({required bool selected}) => {
    'id': selected ? selectedDestinationLayer : destinationsLayer,
    'type': 'symbol',
    'source': 'campus-destinations',
    'slot': 'top',
    'filter': selected
        ? CampusCartography.selectedFilter(null)
        : CampusCartography.destinationFilter(null),
    'layout': {
      if (!selected) 'symbol-sort-key': ['get', 'priority'],
      'icon-image': selected ? 'campus-pin-selected' : 'campus-pin',
      'icon-anchor': 'bottom',
      'icon-size': selected
          ? .87
          : CampusCartography.zoomRamp(
              CampusCartography.minimumZoom,
              .56,
              CampusCartography.detailZoom,
              .68,
            ),
      'icon-allow-overlap': selected,
      'icon-pitch-alignment': 'viewport',
      'icon-rotation-alignment': 'viewport',
      'text-field': ['get', 'label'],
      'text-size': selected ? 13 : 12,
      'text-anchor': 'top',
      'text-offset': [0, .35],
      'text-max-width': 12,
      'text-allow-overlap': selected,
      'text-optional': !selected,
    },
    'paint': {
      'icon-emissive-strength': 1,
      'text-color': CampusMapTokens.destination,
      'text-halo-color': CampusMapTokens.casing,
      'text-halo-width': 1.5,
      'text-emissive-strength': 1,
    },
  };

  static const buildingColor = [
    'case',
    buildingSelected,
    CampusMapTokens.buildingSelection,
    CampusMapTokens.building,
  ];

  static const buildingSelected = [
    'boolean',
    ['feature-state', 'selected'],
    false,
  ];
}
