import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart' as mb;

import '../../../domain/models/campus/campus_data.dart';
import 'campus_cartography.dart';

class CampusEnvironmentModels {
  CampusEnvironmentModels(this._map);

  final mb.MapboxMap _map;
  static const _trees = 'campus-tree-models';
  static const _gate = 'campus-main-gate-model';
  bool _gateAvailable = false;
  bool? _gateVisible;

  void reset() {
    _gateAvailable = false;
    _gateVisible = null;
  }

  Future<void> install(Json site) async {
    final properties = (site['features'] as List).map(
      (feature) => feature['properties'] as Json,
    );
    if (properties.any((p) => p['kind'] == 'tree' && p['height_m'] != null)) {
      await _install(
        id: _trees,
        asset: 'campus-canopy',
        minimumZoom: CampusCartography.treeZoom,
        filter: [
          'all',
          [
            '==',
            ['get', 'kind'],
            'tree',
          ],
          ['has', 'height_m'],
        ],
        paint: {
          'model-scale': ['get', 'model_scale'],
          'model-rotation': ['get', 'model_rotation'],
          'model-cast-shadows': false,
          'model-receive-shadows': true,
          'model-opacity': CampusCartography.zoomRamp(
            CampusCartography.treeZoom,
            .12,
            CampusCartography.fullTreeOpacityZoom,
            1,
          ),
        },
      );
    }
    if (properties.any((p) => p['model'] == 'main_gate')) {
      _gateAvailable = await _install(
        id: _gate,
        asset: 'campus-main-gate',
        minimumZoom: CampusCartography.gateModelZoom,
        initiallyVisible: false,
        filter: [
          '==',
          ['get', 'model'],
          'main_gate',
        ],
        paint: {
          'model-rotation': ['get', 'model_rotation'],
        },
      );
    }
    await camera(await _map.getCameraState());
  }

  Future<bool> _install({
    required String id,
    required String asset,
    required double minimumZoom,
    bool initiallyVisible = true,
    required List<Object> filter,
    required Json paint,
  }) async {
    try {
      if (await _map.styleLayerExists(id)) return true;
      const directory = 'asset://assets/maps/campus';
      final uri = '$directory/$asset.glb';
      await _map.addStyleModel(
        id,
        await mb.MapboxMapsOptions.getFlutterAssetPath(uri) ?? uri,
      );
      await _map.addStyleLayer(
        jsonEncode({
          'id': id,
          'type': 'model',
          'source': 'campus-site',
          'slot': 'middle',
          'minzoom': minimumZoom,
          'filter': filter,
          'layout': {
            'model-id': id,
            'visibility': initiallyVisible ? 'visible' : 'none',
          },
          'paint': paint,
        }),
        null,
      );
      return true;
    } on PlatformException {
      return false;
    }
  }

  Future<void> camera(mb.CameraState camera) async {
    if (!_gateAvailable) return;
    final gate = camera.pitch >= CampusCartography.gateModelPitch;
    if (gate == _gateVisible) return;
    _gateVisible = gate;
    await _visibility(_gate, gate);
  }

  Future<void> _visibility(String id, bool visible) => _map
      .setStyleLayerProperty(id, 'visibility', visible ? 'visible' : 'none');
}
