import 'dart:convert';

import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart' as mb;

import '../../../domain/models/campus/campus_data.dart';
import '../../../domain/models/campus/campus_route.dart';
import '../../../domain/models/campus/geo_point.dart';
import '../../../domain/models/campus/navigation_fix.dart';
import '../widgets/campus_map_tokens.dart';
import 'campus_building_selection.dart';
import 'campus_cartography.dart';
import 'campus_environment_models.dart';
import 'campus_map_adapter.dart';
import 'campus_style_data.dart';
import 'campus_site_layers.dart';
import 'campus_marker_images.dart';

class MapboxCampusAdapter implements CampusMapAdapter {
  MapboxCampusAdapter(this.map, {required this.reducedMotion});
  final mb.MapboxMap map;
  late final _selection = CampusBuildingSelection(map);
  late final _environment = CampusEnvironmentModels(map);
  bool Function() reducedMotion;
  CampusData? _data;
  bool _threeDimensional = true;
  bool _installed = false;
  int _cameraGeneration = 0;
  double? _legalBottom;
  double topPadding = 140, bottomPadding = 180, rightPadding = 80;
  @override
  Future<void> viewport({
    required double top,
    required double right,
    required double bottom,
    required double legalBottom,
  }) async {
    topPadding = top;
    rightPadding = right;
    bottomPadding = bottom;
    _legalBottom = legalBottom;
    await ornaments();
  }

  mb.Point point(GeoPoint p) =>
      mb.Point(coordinates: mb.Position(p.longitude, p.latitude));
  mb.MbxEdgeInsets get padding => mb.MbxEdgeInsets(
    top: topPadding,
    left: 32,
    right: rightPadding,
    bottom: bottomPadding,
  );

  @override
  Future<void> install(
    CampusData data, {
    required bool debugGraph,
    required bool dark,
  }) async {
    _installed = false;
    _selection.reset();
    _environment.reset();
    _data = data;
    await map.setBounds(
      mb.CameraBoundsOptions(
        bounds: mb.CoordinateBounds(
          southwest: point(data.cameraBounds.first),
          northeast: point(data.cameraBounds.last),
          infiniteBounds: false,
        ),
        minZoom: CampusCartography.minimumZoom,
        maxZoom: CampusCartography.maximumZoom,
        minPitch: 0,
        maxPitch: 65,
      ),
    );
    await light(dark);
    await map.compass.updateSettings(mb.CompassSettings(enabled: false));
    await map.scaleBar.updateSettings(mb.ScaleBarSettings(enabled: false));
    // Keep required logo and attribution visible in an unobstructed map strip.
    await ornaments();
    final owned = CampusStyleData.approvedBuildings(data);
    final sources = <String, Json>{
      'campus-buildings': owned,
      'campus-site': data.siteFeatures,
      'campus-replacements': CampusStyleData.clips(data),
      'campus-destinations': CampusStyleData.destinations(data),
      'campus-boundary': data.boundary,
      'campus-route': featureCollection([]),
      'campus-endpoints': featureCollection([]),
      'campus-position': featureCollection([]),
    };
    for (final entry in sources.entries) {
      if (await map.styleSourceExists(entry.key)) {
        await map.setStyleSourceProperty(
          entry.key,
          'data',
          jsonEncode(entry.value),
        );
      } else {
        await map.addSource(
          mb.GeoJsonSource(
            id: entry.key,
            data: jsonEncode(entry.value),
            attribution: entry.key == 'campus-site' && !data.fixture
                ? 'University of Balamand GIS Center. Photogrammetry by Ali Ahmad Al Nabulsi and Mohammad Hani Abou Naasse. West gate © OpenStreetMap contributors.'
                : null,
          ),
        );
      }
    }
    // The scoped clip affects Standard building geometry at approved masks.
    // Additional model and symbol clipping would also catch trees and labels.
    if (!await map.styleLayerExists('campus-clip')) {
      await map.addLayer(
        mb.ClipLayer(
          id: 'campus-clip',
          sourceId: 'campus-replacements',
          clipLayerScope: ['basemap'],
        ),
      );
    }
    await CampusMarkerImages.install(map);
    for (final layer in [
      ...CampusSiteLayers.layers,
      ...CampusStyleData.overlayLayers,
    ]) {
      if (!await map.styleLayerExists(layer['id'] as String)) {
        await map.addStyleLayer(jsonEncode(layer), null);
      }
    }
    if (debugGraph) await _debug(data);
    await _environment.install(data.siteFeatures);
    _selection.install(data.buildings, owned);
    _installed = true;
  }

  Future<void> ornaments() async {
    await map.logo.updateSettings(
      mb.LogoSettings(
        enabled: true,
        position: mb.OrnamentPosition.BOTTOM_LEFT,
        marginLeft: 12,
        marginBottom: _legalBottom ?? bottomPadding - 24,
      ),
    );
    await map.attribution.updateSettings(
      mb.AttributionSettings(
        enabled: true,
        clickable: true,
        position: mb.OrnamentPosition.BOTTOM_LEFT,
        marginLeft: 104,
        marginBottom: _legalBottom ?? bottomPadding - 24,
      ),
    );
  }

  Future<void> _debug(CampusData data) async {
    for (final entry in <String, Json>{
      'campus-debug-edges': featureCollection(
        data.edges.values.map((e) => lineFeature(e.points, {'id': e.id})),
      ),
      'campus-debug-nodes': featureCollection(
        data.nodes.values.map((n) => pointFeature(n.point, {'id': n.id})),
      ),
      'campus-debug-entrances': featureCollection(
        data.entrances.values.map((e) => pointFeature(e.point, {'id': e.id})),
      ),
    }.entries) {
      if (!await map.styleSourceExists(entry.key)) {
        await map.addSource(
          mb.GeoJsonSource(id: entry.key, data: jsonEncode(entry.value)),
        );
      }
    }
    for (final layer in <Json>[
      {
        'id': 'campus-debug-edges',
        'type': 'line',
        'source': 'campus-debug-edges',
        'paint': {'line-color': '#D14FAD', 'line-width': 2},
      },
      {
        'id': 'campus-debug-nodes',
        'type': 'circle',
        'source': 'campus-debug-nodes',
        'paint': {'circle-color': '#D14FAD', 'circle-radius': 4},
      },
      {
        'id': 'campus-debug-entrances',
        'type': 'circle',
        'source': 'campus-debug-entrances',
        'paint': {'circle-color': '#2D9D4C', 'circle-radius': 7},
      },
      for (final type in ['nodes', 'edges', 'entrances'])
        {
          'id': 'campus-debug-$type-labels',
          'type': 'symbol',
          'source': 'campus-debug-$type',
          'layout': {
            'text-field': ['get', 'id'],
            'text-size': 10,
            'text-offset': [0, 1.5],
            'text-allow-overlap': true,
          },
          'paint': {
            'text-color': '#79276A',
            'text-halo-color': '#FFFFFF',
            'text-halo-width': 1,
          },
        },
    ]) {
      if (!await map.styleLayerExists(layer['id'] as String)) {
        await map.addStyleLayer(jsonEncode(layer), null);
      }
    }
  }

  @override
  Future<void> light(bool dark) async {
    await map.setStyleImportConfigProperties('basemap', {
      'lightPreset': dark ? 'night' : 'day',
      'colorBuildings': CampusMapTokens.building,
      'colorBuildingSelect': CampusMapTokens.buildingSelection,
      'colorRoads': dark ? CampusMapTokens.roadNight : CampusMapTokens.roadDay,
      'showPointOfInterestLabels': false,
      'colorGreenspace': dark
          ? CampusMapTokens.greenspaceNight
          : CampusMapTokens.greenspaceDay,
    });
    _selection.cameraChanged();
  }

  @override
  Future<void> route(
    CampusRoute? route, {
    List<CampusRoute> alternatives = const [],
  }) async {
    if (!_installed) return;
    await map.setStyleSourceProperty(
      'campus-route',
      'data',
      jsonEncode(CampusStyleData.route(route, alternatives: alternatives)),
    );
    await map.setStyleSourceProperty(
      'campus-endpoints',
      'data',
      jsonEncode(CampusStyleData.endpoints(route)),
    );
  }

  @override
  Future<void> highlight(String? buildingId) => _selection.select(buildingId);

  Future<String?> nativeBuilding(mb.FeaturesetFeature feature) =>
      _selection.nativeBuilding(feature);

  void selectionCameraChanged() => _selection.cameraChanged();

  Future<void> environmentCameraChanged(mb.CameraState camera) async {
    if (_installed) await _environment.camera(camera);
  }

  Future<void> refreshBuildingSelection() => _selection.refresh();

  @override
  Future<void> selectDestination(String? destinationId) async {
    if (!_installed) return;
    await map.setStyleLayerProperty(
      CampusStyleData.destinationsLayer,
      'filter',
      CampusCartography.destinationFilter(destinationId),
    );
    await map.setStyleLayerProperty(
      CampusStyleData.selectedDestinationLayer,
      'filter',
      CampusCartography.selectedFilter(destinationId),
    );
  }

  @override
  Future<void> reload() {
    _installed = false;
    _selection.reset();
    _environment.reset();
    return map.loadStyleURI(mb.MapboxStyles.STANDARD);
  }

  @override
  Future<void> position(NavigationFix? fix, {required bool simulated}) async {
    if (_installed) {
      await map.setStyleSourceProperty(
        'campus-position',
        'data',
        jsonEncode(CampusStyleData.position(fix, simulated: simulated)),
      );
    }
  }

  Future<void> _camera(
    mb.CameraOptions camera, {
    int milliseconds = 650,
  }) async {
    final generation = ++_cameraGeneration;
    await map.cancelCameraAnimation();
    if (generation != _cameraGeneration) return;
    if (reducedMotion()) {
      await map.setCamera(camera);
    } else {
      await map.easeTo(camera, mb.MapAnimationOptions(duration: milliseconds));
    }
  }

  @override
  Future<void> focus(
    GeoPoint coordinate, {
    double? heading,
    bool navigation = false,
  }) => _camera(
    mb.CameraOptions(
      center: point(coordinate),
      zoom: navigation ? 18.5 : null,
      pitch: navigation ? (_threeDimensional ? 50 : 0) : null,
      bearing: navigation ? heading : null,
      padding: padding,
    ),
    milliseconds: navigation ? 450 : 650,
  );
  @override
  Future<void> fit(
    CampusRoute route, {
    List<CampusRoute> alternatives = const [],
  }) async {
    if (route.points.length < 2) {
      await focus(route.end);
      return;
    }
    final camera = await map.cameraForCoordinatesPadding(
      [
        ...route.points.map(point),
        for (final alternative in alternatives)
          ...alternative.points.map(point),
      ],
      mb.CameraOptions(
        bearing: (await map.getCameraState()).bearing,
        pitch: (await map.getCameraState()).pitch,
        padding: padding,
      ),
      null,
      19,
      null,
    );
    await _camera(camera);
  }

  @override
  Future<void> overview() => _camera(
    mb.CameraOptions(
      center: point(_data!.center),
      zoom: CampusCartography.overviewZoom,
      pitch: _threeDimensional ? CampusCartography.overviewPitch : 0,
      bearing: 0,
      padding: padding,
    ),
  );
  @override
  Future<void> north() => _camera(mb.CameraOptions(bearing: 0));
  @override
  Future<void> perspective(bool threeDimensional) async {
    _threeDimensional = threeDimensional;
    await _camera(
      mb.CameraOptions(
        pitch: threeDimensional ? CampusCartography.overviewPitch : 0,
      ),
    );
  }
}
