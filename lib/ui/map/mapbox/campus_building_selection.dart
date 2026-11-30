import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart' as mb;

import '../../../domain/models/campus/campus_data.dart';
import 'campus_building_match.dart';

class CampusBuildingSelection {
  CampusBuildingSelection(this._map);

  // Standard groups these three catalog footprints into one selectable roof.
  // A tile fragment can match one footprint while its state colors the group.
  static const _sharedNativeRoof = {
    'uob-survey-b08', // Faculty of Technology
    'uob-survey-b09', // Issam Fares Library Learning Center
    'uob-survey-b46', // Campus Building northwest of Engineering
  };

  final mb.MapboxMap _map;
  final _standard = mb.StandardBuildings();
  final _rendered = <String, Set<String>>{};
  final _native = <mb.FeaturesetFeatureId, mb.FeaturesetFeature>{};
  CampusBuildingMatch? _match;
  String? _selected;
  int _styleRevision = 0;
  bool _needsQuery = false;
  Future<void> _updates = Future<void>.value();

  void reset() {
    _styleRevision++;
    _match = null;
    _rendered.clear();
    _native.clear();
    _selected = null;
    _needsQuery = false;
  }

  void install(Json footprints, Json owned) {
    reset();
    _match = CampusBuildingMatch(footprints);
    for (final feature in owned['features'] as List) {
      final building = feature['properties']['building_id'] as String;
      _rendered.putIfAbsent(building, () => {}).add(feature['id'] as String);
    }
  }

  String? nativeBuilding(mb.FeaturesetFeature feature) {
    final id = _match?.buildingFor(feature.geometry);
    return _rendered.containsKey(id) || _sharedNativeRoof.contains(id)
        ? null
        : id;
  }

  void cameraChanged() {
    if (_selected != null && !_rendered.containsKey(_selected)) {
      _needsQuery = true;
    }
  }

  Future<void> select(String? id) => _queue((revision) async {
    if (id == _selected) return;
    final previous = _rendered[_selected] ?? const <String>{};
    final next = _rendered[id] ?? const <String>{};
    _selected = id;
    for (final feature in _native.values.toList()) {
      if (revision != _styleRevision) return;
      await _map.setFeatureStateForFeaturesetFeature(
        feature,
        mb.StandardBuildingsState(select: false),
      );
    }
    _native.clear();
    for (final (ids, enabled) in [(previous, false), (next, true)]) {
      for (final feature in ids) {
        if (revision != _styleRevision) return;
        await _map.setFeatureState(
          'campus-buildings',
          null,
          feature,
          enabled ? '{"selected":true}' : '{"selected":false}',
        );
      }
    }
    cameraChanged();
    await _query(revision);
  });

  Future<void> refresh() => _needsQuery ? _queue(_query) : Future.value();

  Future<void> _query(int revision) async {
    if (revision != _styleRevision ||
        !_needsQuery ||
        _selected == null ||
        _rendered.containsKey(_selected)) {
      return;
    }
    _needsQuery = false;
    final visible = await _map.queryRenderedFeaturesForFeatureset(
      featureset: _standard,
    );
    for (final feature in visible) {
      if (revision != _styleRevision) return;
      final id = feature.id;
      if (id == null ||
          _native.containsKey(id) ||
          nativeBuilding(feature) != _selected) {
        continue;
      }
      await _map.setFeatureStateForFeaturesetFeature(
        feature,
        mb.StandardBuildingsState(select: true),
      );
      if (revision == _styleRevision) _native[id] = feature;
    }
  }

  Future<void> _queue(Future<void> Function(int revision) action) {
    final revision = _styleRevision;
    final result = _updates.then((_) async {
      if (revision == _styleRevision && _match != null) await action(revision);
    });
    _updates = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }
}
