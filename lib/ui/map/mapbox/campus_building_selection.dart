import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart' as mb;

import '../../../domain/models/campus/campus_data.dart';
import 'campus_building_match.dart';

class CampusBuildingSelection {
  CampusBuildingSelection(this._map);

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

  Future<String?> nativeBuilding(mb.FeaturesetFeature feature) async {
    final id = feature.id;
    final revision = _styleRevision;
    if (id == null || _match == null) return null;
    final visible = await _nativeParts();
    if (revision != _styleRevision) return null;
    return _owner(visible[id] ?? [feature]);
  }

  String? _owner(List<mb.FeaturesetFeature> parts) {
    final building = _match?.buildingForParts(parts.map((f) => f.geometry));
    return _rendered.containsKey(building) ? null : building;
  }

  Future<Map<mb.FeaturesetFeatureId, List<mb.FeaturesetFeature>>>
  _nativeParts() async {
    final result = <mb.FeaturesetFeatureId, List<mb.FeaturesetFeature>>{};
    final visible = await _map.queryRenderedFeaturesForFeatureset(
      featureset: _standard,
    );
    for (final feature in visible) {
      if (feature.id case final id?) {
        result.putIfAbsent(id, () => []).add(feature);
      }
    }
    return result;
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
    final visible = await _nativeParts();
    for (final entry in visible.entries) {
      if (revision != _styleRevision) return;
      final selected = _owner(entry.value) == _selected;
      if (_native.containsKey(entry.key) == selected) continue;
      final feature = entry.value.first;
      await _map.setFeatureStateForFeaturesetFeature(
        feature,
        mb.StandardBuildingsState(select: selected),
      );
      if (revision != _styleRevision) return;
      if (selected) {
        _native[entry.key] = feature;
      } else {
        _native.remove(entry.key);
      }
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
