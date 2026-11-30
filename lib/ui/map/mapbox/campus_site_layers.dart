import '../../../domain/models/campus/campus_data.dart';
import '../widgets/campus_map_tokens.dart';

abstract final class CampusSiteLayers {
  static List<Json> get layers => [
    _area('greenspace', CampusMapTokens.woodland, .3),
    _area('sports', CampusMapTokens.sportsSurface, .28),
    _area('parking', CampusMapTokens.pavedSurface, .36),
    _area('gate', CampusMapTokens.gate, .65),
    _line('road', CampusMapTokens.pavedSurface, 2),
    _line('walkway', CampusMapTokens.walkway, 2.5),
    {
      'id': 'campus-tree-crowns',
      'type': 'circle',
      'source': 'campus-site',
      'slot': 'bottom',
      'minzoom': 17.8,
      'filter': _kind('tree'),
      'paint': {
        'circle-color': CampusMapTokens.treeCrown,
        'circle-opacity': .42,
        'circle-pitch-alignment': 'map',
        'circle-pitch-scale': 'map',
        'circle-radius': [
          'interpolate',
          ['exponential', 2],
          ['zoom'],
          17.8,
          [
            'max',
            1.0,
            [
              '*',
              ['get', 'radius_m'],
              3.5,
            ],
          ],
          21,
          [
            'min',
            48.0,
            [
              '*',
              ['get', 'radius_m'],
              32.0,
            ],
          ],
        ],
      },
    },
  ];

  static List<Object> _kind(String kind) => [
    '==',
    ['get', 'kind'],
    kind,
  ];

  static Json _area(String kind, String color, double opacity) => {
    'id': 'campus-site-$kind',
    'type': 'fill',
    'source': 'campus-site',
    'slot': 'bottom',
    'filter': _kind(kind),
    'paint': {'fill-color': color, 'fill-opacity': opacity},
  };

  static Json _line(String kind, String color, double width) => {
    'id': 'campus-site-$kind',
    'type': 'line',
    'source': 'campus-site',
    'slot': 'middle',
    'minzoom': 16,
    'filter': _kind(kind),
    'layout': {'line-cap': 'round', 'line-join': 'round'},
    'paint': {
      'line-color': color,
      'line-width': width,
      'line-opacity': .75,
      'line-emissive-strength': .7,
    },
  };
}
