import '../../../domain/models/campus/campus_data.dart';

abstract final class CampusCartography {
  static const minimumZoom = 14.0;
  static const overviewZoom = 15.6;
  static const maximumZoom = 21.0;
  static const overviewPitch = 45.0;

  static const roadZoom = 15.6;
  static const walkZoom = 16.8;
  static const parkingZoom = 17.4;
  static const gateModelZoom = 17.0;
  static const gateModelPitch = 12.0;
  static const treeZoom = 17.8;
  static const fullTreeOpacityZoom = 18.05;
  static const detailZoom = 18.6;

  // Mapbox evaluates zoom expressions in filters at integer zoom levels.
  static const landmarkZoom = 16.0;
  static const academicZoom = 17.0;
  static const secondaryZoom = 18.0;
  static const localZoom = 19.0;

  static const _identity = 0;
  static const _mainGate = 1;
  static const _landmark = 2;
  static const _academic = 3;
  static const _secondary = 4;
  static const _local = 5;
  static const _searchOnly = 6;

  static int priority(CampusDestination destination) {
    switch (destination.id) {
      case 'uob-campus':
        return _identity;
      case 'uob-main-gate-place':
        return _mainGate;
      case 'uob-survey-b02-place':
      case 'uob-survey-b06-place':
      case 'uob-athletics-track-place':
        return _landmark;
      case 'uob-survey-b07-place':
      case 'uob-survey-b21-place':
        return _academic;
      // Plan candidates without corroborated roofs remain available in search.
      case 'uob-survey-b30-place':
      case 'uob-survey-b31-place':
      case 'uob-survey-b33-place':
      case 'uob-survey-b36-place':
      case 'uob-survey-b38-place':
      case 'uob-survey-b40-place':
      case 'uob-survey-b41-place':
        return _searchOnly;
      // One map label for the school cluster. The individual wings remain
      // selectable via their roofs and the campus catalog.
      case 'uob-survey-b37-place':
      case 'uob-survey-b39-place':
        return _searchOnly;
    }
    return switch (destination.category) {
      'Campus' => _identity,
      'Library' => _landmark,
      'Academic' || 'Student services' || 'Administration' => _academic,
      'Parking' ||
      'Residence' ||
      'Gates' ||
      'Facilities' ||
      'Sports' => _secondary,
      _ => _local,
    };
  }

  static String label(CampusDestination destination) =>
      _labels[destination.id] ?? destination.name;

  static const _labels = {
    'uob-campus': 'University of\nBalamand',
    'uob-survey-b00-place': 'Theology Institute',
    'uob-survey-b04-place': 'ALBA · 4',
    'uob-survey-b09-place': 'Issam Fares Library',
    'uob-survey-b12-place': 'ALBA · 3',
    'uob-survey-b13-place': 'Faculty of Medicine',
    'uob-survey-b15-place': 'Engineering Labs',
    'uob-survey-b20-place': 'Faculty Housing · 20',
    'uob-survey-b22-place': 'CASID',
    'uob-survey-b23-place': 'Faculty Housing · 23',
    'uob-survey-b24-place': 'Business School',
    'uob-survey-b25-place': 'Male Dormitories',
    'uob-survey-b27-place': 'Female Dormitories',
    'uob-survey-b28-place': 'School of Tourism',
    'uob-survey-b34-place': 'Lady of Balamand High School',
    'uob-survey-b43-place': 'West Parking Structure',
    'uob-survey-b46-place': 'Northwest Engineering Building',
    'uob-survey-b48-place': 'North Campus Structure',
    'uob-southwest-parking-place': 'Southwest Parking',
    'uob-west-approach-parking-place': 'West Approach Parking',
  };

  static List<Object> destinationFilter(String? selected) => [
    'all',
    ['!', selectedFilter(selected)],
    [
      'step',
      ['zoom'],
      _visiblePriority(_mainGate),
      landmarkZoom,
      _visiblePriority(_landmark),
      academicZoom,
      _visiblePriority(_academic),
      secondaryZoom,
      _visiblePriority(_secondary),
      localZoom,
      _visiblePriority(_local),
    ],
  ];

  static List<Object> _visiblePriority(int threshold) => [
    '<=',
    ['get', 'priority'],
    threshold,
  ];

  static List<Object> selectedFilter(String? selected) => [
    '==',
    ['get', 'id'],
    selected ?? '',
  ];

  static List<Object> zoomRamp(
    double start,
    double first,
    double end,
    double last,
  ) => [
    'interpolate',
    ['linear'],
    ['zoom'],
    start,
    first,
    end,
    last,
  ];
}
