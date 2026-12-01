import 'dart:math' as math;

import '../models/campus/campus_data.dart';
import '../models/campus/geo_point.dart';

bool samePathJunction(
  CampusData data,
  PedestrianEdge first,
  PedestrianEdge second,
  LineProjection a,
  LineProjection b,
) {
  if (first.level != second.level) return false;
  if (first.walkableAreaId != null &&
      first.walkableAreaId == second.walkableAreaId) {
    return true;
  }
  return [first.from, first.to].any((id) {
    if (second.from != id && second.to != id) return false;
    final junction = data.nodes[id]!.point;
    return junction.distanceTo(a.point) <= 2 &&
        junction.distanceTo(b.point) <= 2;
  });
}

bool crossesCampusBuilding(Json buildings, GeoPoint from, GeoPoint to) {
  for (final feature in buildings['features'] as List) {
    final geometry = feature['geometry'] as Json;
    final coordinates = geometry['coordinates'] as List;
    final polygons = geometry['type'] == 'Polygon'
        ? [coordinates]
        : coordinates.cast<List>();
    for (final polygon in polygons) {
      final rings = polygon
          .cast<List>()
          .map((ring) => ring.map(GeoPoint.parse).toList())
          .toList();
      if (_inside(from, rings.first) &&
          !rings.skip(1).any((ring) => _inside(from, ring))) {
        return true;
      }
      if (rings.any((ring) => _crossesRing(from, to, ring))) return true;
    }
  }
  return false;
}

bool _inside(GeoPoint point, List<GeoPoint> ring) {
  var inside = false;
  for (var i = 1; i < ring.length; i++) {
    final a = ring[i - 1];
    final b = ring[i];
    if ((a.latitude > point.latitude) == (b.latitude > point.latitude)) {
      continue;
    }
    final crossing =
        a.longitude +
        (b.longitude - a.longitude) *
            (point.latitude - a.latitude) /
            (b.latitude - a.latitude);
    if (crossing > point.longitude) inside = !inside;
  }
  return inside;
}

bool _crossesRing(GeoPoint from, GeoPoint to, List<GeoPoint> ring) {
  for (var i = 1; i < ring.length; i++) {
    final a = ring[i - 1];
    final b = ring[i];
    if (math.max(from.longitude, to.longitude) <
            math.min(a.longitude, b.longitude) ||
        math.min(from.longitude, to.longitude) >
            math.max(a.longitude, b.longitude) ||
        math.max(from.latitude, to.latitude) <
            math.min(a.latitude, b.latitude) ||
        math.min(from.latitude, to.latitude) >
            math.max(a.latitude, b.latitude)) {
      continue;
    }
    if (_side(from, to, a) * _side(from, to, b) <= 0 &&
        _side(a, b, from) * _side(a, b, to) <= 0) {
      return true;
    }
  }
  return false;
}

double _side(GeoPoint a, GeoPoint b, GeoPoint point) =>
    (b.longitude - a.longitude) * (point.latitude - a.latitude) -
    (b.latitude - a.latitude) * (point.longitude - a.longitude);
