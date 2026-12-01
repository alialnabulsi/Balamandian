import 'campus_data.dart';
import 'geo_point.dart';

class RouteArc {
  const RouteArc(this.edge, this.from, this.to, this.points);
  final PedestrianEdge edge;
  final String from, to;
  final List<GeoPoint> points;
  double get distance => lineLength(points);
}

class CampusRoute {
  CampusRoute({
    required List<RouteArc> arcs,
    required this.start,
    required this.end,
    this.entranceId,
    this.arrivalType = 'door',
    this.arrivalEvidence = RouteEvidence.fieldConfirmed,
    this.departureEvidence = RouteEvidence.fieldConfirmed,
    this.arrivalAccessibility = PathAccessibility.unknown,
    this.walkingSpeed = 1.25,
    double? cost,
  }) : arcs = List.unmodifiable(arcs) {
    if (!walkingSpeed.isFinite || walkingSpeed <= 0) {
      throw ArgumentError('Invalid walking speed.');
    }
    final joined = <GeoPoint>[start];
    for (final arc in arcs) {
      for (final p in arc.points) {
        if (joined.last.distanceTo(p) > .001) joined.add(p);
      }
    }
    points = List.unmodifiable(joined);
    distance = lineLength(points);
    this.cost = cost ?? distance;
  }
  final List<RouteArc> arcs;
  final GeoPoint start, end;
  final String? entranceId;
  final String arrivalType;
  final RouteEvidence arrivalEvidence;
  final RouteEvidence departureEvidence;
  final PathAccessibility arrivalAccessibility;
  final double walkingSpeed;
  late final List<GeoPoint> points;
  late final double distance;
  late final double cost;
  Duration get duration => Duration(seconds: (distance / walkingSpeed).ceil());
  bool get provisional =>
      departureEvidence != RouteEvidence.fieldConfirmed ||
      arrivalEvidence != RouteEvidence.fieldConfirmed ||
      arcs.any((arc) => arc.edge.evidence != RouteEvidence.fieldConfirmed);
  String get arrivalLabel => switch (arrivalType) {
    'approach' => 'the outdoor approach',
    'gate' => 'the gate approach',
    _ => 'the entrance',
  };
  bool get accessibilityVerified =>
      !provisional &&
      arrivalAccessibility == PathAccessibility.verified &&
      arcs.isNotEmpty &&
      arcs.every(
        (a) =>
            a.edge.accessibility == PathAccessibility.verified &&
            a.edge.type != 'stairs',
      );
}

class RouteOrigin {
  const RouteOrigin.node(
    this.nodeId, {
    this.evidence = RouteEvidence.fieldConfirmed,
  }) : point = null,
       accuracy = null,
       destinationId = null;
  const RouteOrigin.point(this.point, {this.accuracy})
    : nodeId = null,
      destinationId = null,
      evidence = RouteEvidence.fieldConfirmed;
  const RouteOrigin.destination(this.destinationId)
    : nodeId = null,
      point = null,
      accuracy = null,
      evidence = RouteEvidence.fieldConfirmed;
  final String? nodeId, destinationId;
  final GeoPoint? point;
  final double? accuracy;
  final RouteEvidence evidence;
}

class CampusRoutingException implements Exception {
  const CampusRoutingException(this.message);
  final String message;
  @override
  String toString() => message;
}
