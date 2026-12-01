import 'dart:math' as math;

import '../../../domain/models/campus/campus_data.dart';
import '../../../domain/models/campus/geo_point.dart';

/// Matches the geometry returned by Standard to catalog footprints. Each
/// vendor part must belong predominantly to one group, even at shared walls.
class CampusBuildingMatch {
  CampusBuildingMatch(Json source) {
    for (final feature in source['features'] as List) {
      final id = feature['properties']['building_id'] as String;
      final geometry = _polygons(feature['geometry'] as Json);
      _footprints.putIfAbsent(id, () => []).addAll(geometry);
      final minimum = feature['properties']['standard_min_cover'];
      if (minimum is num && minimum >= .45 && minimum <= 1) {
        _minimums[id] = minimum.toDouble();
      }
    }
  }

  final Map<String, List<_Polygon>> _footprints = {};
  final Map<String, double> _minimums = {};

  String? buildingFor(Map<String?, Object?> geometry) =>
      buildingForParts([geometry]);

  String? buildingForParts(Iterable<Map<String?, Object?>> geometries) {
    final areas = <String, double>{};
    var total = 0.0;
    for (final part in geometries.expand(_polygons)) {
      final candidates = {
        for (final entry in _footprints.entries)
          if (entry.value.any((p) => p.overlapsBounds(part)))
            entry.key: entry.value,
      };
      final sampleArea = (part.east - part.west) * (part.north - part.south);
      for (final point in part.interiorSamples()) {
        total += sampleArea;
        for (final entry in candidates.entries) {
          if (entry.value.any((p) => p.contains(point))) {
            areas.update(
              entry.key,
              (area) => area + sampleArea,
              ifAbsent: () => sampleArea,
            );
          }
        }
      }
    }
    if (total == 0 || areas.isEmpty) return null;
    final ranked = areas.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final best = ranked.first;
    final next = ranked.length > 1 ? ranked[1].value : 0;
    final minimum = _minimums[best.key] ?? .72;
    return best.value / total >= minimum && next / total <= .14
        ? best.key
        : null;
  }

  static Iterable<_Polygon> _polygons(Map<String?, Object?> geometry) sync* {
    final coordinates = geometry['coordinates'];
    if (coordinates is! List) return;
    final parts = switch (geometry['type']) {
      'Polygon' => [coordinates],
      'MultiPolygon' => coordinates,
      _ => const [],
    };
    for (final part in parts) {
      if (part is! List || part.isEmpty) continue;
      final rings = <List<GeoPoint>>[];
      for (final ring in part) {
        if (ring is! List || ring.length < 4) break;
        final points = <GeoPoint>[];
        for (final position in ring) {
          if (position is! List ||
              position.length < 2 ||
              position[0] is! num ||
              position[1] is! num) {
            break;
          }
          final lon = (position[0] as num).toDouble();
          final lat = (position[1] as num).toDouble();
          if (!lon.isFinite || !lat.isFinite) break;
          points.add(GeoPoint(lon, lat));
        }
        if (points.length != ring.length) break;
        rings.add(points);
      }
      if (rings.length == part.length) yield _Polygon(rings);
    }
  }
}

class _Polygon {
  _Polygon(this.rings) {
    for (final point in rings.first) {
      west = math.min(west, point.longitude);
      east = math.max(east, point.longitude);
      south = math.min(south, point.latitude);
      north = math.max(north, point.latitude);
    }
  }

  final List<List<GeoPoint>> rings;
  double west = double.infinity;
  double east = double.negativeInfinity;
  double south = double.infinity;
  double north = double.negativeInfinity;

  bool overlapsBounds(_Polygon other) =>
      west < other.east &&
      east > other.west &&
      south < other.north &&
      north > other.south;

  bool contains(GeoPoint point) =>
      point.longitude >= west &&
      point.longitude <= east &&
      point.latitude >= south &&
      point.latitude <= north &&
      _insideRing(point, rings.first) &&
      !rings.skip(1).any((ring) => _insideRing(point, ring));

  Iterable<GeoPoint> interiorSamples() sync* {
    const cells = 10;
    for (var x = 0; x < cells; x++) {
      for (var y = 0; y < cells; y++) {
        final point = GeoPoint(
          west + (east - west) * (x + .5) / cells,
          south + (north - south) * (y + .5) / cells,
        );
        if (contains(point)) yield point;
      }
    }
  }

  static bool _insideRing(GeoPoint point, List<GeoPoint> ring) {
    var inside = false;
    for (var i = 1; i < ring.length; i++) {
      final a = ring[i - 1];
      final b = ring[i];
      if ((a.latitude > point.latitude) == (b.latitude > point.latitude)) {
        continue;
      }
      final x =
          a.longitude +
          (b.longitude - a.longitude) *
              (point.latitude - a.latitude) /
              (b.latitude - a.latitude);
      if (point.longitude < x) inside = !inside;
    }
    return inside;
  }
}
