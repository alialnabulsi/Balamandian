import '../../../domain/models/campus/campus_data.dart';
import '../widgets/campus_map_tokens.dart';
import 'campus_cartography.dart';

abstract final class CampusSiteLayers {
  static List<Json> get layers => [
    _area('greenspace', CampusMapTokens.woodland, .3),
    _area(
      'sports',
      [
        'case',
        _runningTrack,
        CampusMapTokens.runningTrack,
        CampusMapTokens.sportsSurface,
      ],
      ['case', _runningTrack, 1, .28],
    ),
    _area(
      'parking',
      CampusMapTokens.pavedSurface,
      .36,
      minimumZoom: CampusCartography.parkingZoom,
    ),
    _area('gate', CampusMapTokens.gate, .65),
    _area(
      'stairs',
      CampusMapTokens.stoneSteps,
      .86,
      minimumZoom: CampusCartography.detailZoom,
    ),
    _line(
      'road',
      CampusMapTokens.pavedSurface,
      CampusCartography.roadZoom,
      2.5,
    ),
    _line('walkway', CampusMapTokens.walkway, CampusCartography.walkZoom, 1.6),
  ];

  static List<Object> _kind(String kind) => [
    '==',
    ['get', 'kind'],
    kind,
  ];

  static const _runningTrack = [
    '==',
    ['get', 'surface'],
    'running_track',
  ];

  static Json _area(
    String kind,
    Object color,
    Object opacity, {
    double? minimumZoom,
  }) => {
    'id': 'campus-site-$kind',
    'type': 'fill',
    'source': 'campus-site',
    'slot': 'bottom',
    'minzoom': minimumZoom ?? CampusCartography.minimumZoom,
    'filter': _kind(kind),
    'paint': {'fill-color': color, 'fill-opacity': opacity},
  };

  static Json _line(
    String kind,
    String color,
    double minimumZoom,
    double width,
  ) => {
    'id': 'campus-site-$kind',
    'type': 'line',
    'source': 'campus-site',
    'slot': 'middle',
    'minzoom': minimumZoom,
    'filter': _kind(kind),
    'layout': {'line-cap': 'round', 'line-join': 'round'},
    'paint': {
      'line-color': color,
      'line-width': CampusCartography.zoomRamp(
        minimumZoom,
        1,
        CampusCartography.detailZoom,
        width,
      ),
      'line-opacity': CampusCartography.zoomRamp(
        minimumZoom,
        .25,
        minimumZoom + .5,
        .75,
      ),
      'line-emissive-strength': .7,
    },
  };
}
