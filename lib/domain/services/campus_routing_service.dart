import '../models/campus/campus_data.dart';
import '../models/campus/campus_route.dart';
import '../models/campus/geo_point.dart';
import 'campus_routing_geometry.dart';

/// Policies may add nonnegative penalties; geometric distance remains a lower
/// bound, keeping the great-circle A* heuristic admissible and consistent.
class WalkingPolicy {
  const WalkingPolicy({
    this.avoidStairs = false,
    this.requireVerifiedAccess = false,
    this.allowProvisional = true,
    this.preferPedestrian = false,
  });
  final bool avoidStairs, requireVerifiedAccess;
  final bool allowProvisional, preferPedestrian;
  bool _permitsEvidence(RouteEvidence evidence) =>
      evidence == RouteEvidence.fieldConfirmed ||
      (allowProvisional && evidence == RouteEvidence.sourceSupported);

  bool permitsEntrance(CampusEntrance entrance) =>
      !entrance.restricted &&
      _permitsEvidence(entrance.evidence) &&
      (!requireVerifiedAccess ||
          entrance.accessibility == PathAccessibility.verified);

  bool permits(PedestrianEdge edge) =>
      !edge.restricted &&
      _permitsEvidence(edge.evidence) &&
      !(avoidStairs && edge.type == 'stairs') &&
      !(requireVerifiedAccess &&
          (edge.type == 'stairs' ||
              edge.accessibility != PathAccessibility.verified));
  double penalty(PedestrianEdge edge) {
    if (!preferPedestrian) return 0;
    final grade = edge.slope?.abs() ?? 0;
    final gradeCost = grade > .06 ? edge.distance * grade * 2 : 0.0;
    return gradeCost +
        switch (edge.type) {
          'crossing' => 12,
          'shared_road' => edge.distance * .35,
          'stairs' => edge.distance * .25,
          _ => 0,
        };
  }
}

class CampusRoutingService {
  const CampusRoutingService();

  CampusRoute? find(
    CampusData data,
    String start,
    String goal, {
    WalkingPolicy policy = const WalkingPolicy(),
    bool dijkstra = false,
    List<RouteArc> extraArcs = const [],
    GeoPoint? virtualStart,
    Set<String> excludedEdges = const {},
  }) {
    final coordinates = {
      for (final n in data.nodes.values) n.id: n.point,
      '@origin': ?virtualStart,
    };
    if (!coordinates.containsKey(start) || !coordinates.containsKey(goal)) {
      throw const CampusRoutingException('Choose a valid path entrance.');
    }
    final adjacent = <String, List<RouteArc>>{};
    void add(RouteArc arc) => adjacent.putIfAbsent(arc.from, () => []).add(arc);
    for (final e in data.edges.values) {
      if (excludedEdges.contains(e.id) || !policy.permits(e)) continue;
      add(RouteArc(e, e.from, e.to, e.points));
      if (e.bidirectional) {
        add(RouteArc(e, e.to, e.from, e.points.reversed.toList()));
      }
    }
    for (final arc in extraArcs) {
      if (!excludedEdges.contains(arc.edge.id) && policy.permits(arc.edge)) {
        add(arc);
      }
    }
    for (final list in adjacent.values) {
      list.sort(
        (a, b) => '${a.edge.id}:${a.to}'.compareTo('${b.edge.id}:${b.to}'),
      );
    }
    // Account for endpoint digitizing tolerance without overestimating costs.
    var heuristicScale = 1.0;
    for (final arcs in adjacent.values) {
      for (final arc in arcs) {
        final direct = coordinates[arc.from]!.distanceTo(coordinates[arc.to]!);
        if (direct > 0 && arc.distance / direct < heuristicScale) {
          heuristicScale = arc.distance / direct;
        }
      }
    }
    final frontier = _MinHeap();
    final costs = <String, double>{start: 0};
    final previous = <String, RouteArc>{};
    double heuristic(String node) => dijkstra
        ? 0
        : coordinates[node]!.distanceTo(coordinates[goal]!) * heuristicScale;
    frontier.add(_Entry(start, heuristic(start), 0));
    while (frontier.isNotEmpty) {
      final current = frontier.remove();
      if (current.cost > costs[current.node]!) continue;
      if (current.node == goal) {
        final arcs = <RouteArc>[];
        var node = goal;
        while (node != start) {
          final arc = previous[node]!;
          arcs.add(arc);
          node = arc.from;
        }
        return CampusRoute(
          arcs: arcs.reversed.toList(),
          start: coordinates[start]!,
          end: coordinates[goal]!,
          cost: current.cost,
        );
      }
      for (final arc in adjacent[current.node] ?? <RouteArc>[]) {
        final penalty =
            policy.penalty(arc.edge) * (arc.distance / arc.edge.distance);
        if (!penalty.isFinite || penalty < 0) {
          throw ArgumentError(
            'Routing penalties must be finite and nonnegative.',
          );
        }
        final candidate = current.cost + arc.distance + penalty;
        if (candidate >= (costs[arc.to] ?? double.infinity)) continue;
        costs[arc.to] = candidate;
        previous[arc.to] = arc;
        frontier.add(_Entry(arc.to, candidate + heuristic(arc.to), candidate));
      }
    }
    return null;
  }

  CampusRoute plan(
    CampusData data,
    RouteOrigin origin,
    CampusDestination destination, {
    WalkingPolicy policy = const WalkingPolicy(),
    String? entranceId,
    Set<String> excludedEdges = const {},
  }) {
    if (!data.routingAvailable) {
      throw const CampusRoutingException(
        'Campus walking routes are unavailable for this dataset.',
      );
    }
    final targets = destination.entranceIds
        .where((id) => entranceId == null || entranceId == id)
        .map((id) => data.entrances[id]!)
        .where(policy.permitsEntrance)
        .toList();
    if (targets.isEmpty) {
      throw const CampusRoutingException(
        'This destination has no walking approach with these access settings.',
      );
    }
    if (origin.accuracy != null &&
        (!origin.accuracy!.isFinite ||
            origin.accuracy! > 25 ||
            origin.accuracy! < 0)) {
      throw const CampusRoutingException(
        'Your location is too imprecise. Move into open sky or choose a starting entrance.',
      );
    }
    final starts =
        <
          ({
            String node,
            GeoPoint? point,
            List<RouteArc> arcs,
            RouteEvidence evidence,
          })
        >[];
    if (origin.destinationId case final id?) {
      final exits = data.destinations[id]?.entranceIds ?? const [];
      for (final id in exits) {
        final entrance = data.entrances[id]!;
        if (policy.permitsEntrance(entrance)) {
          starts.add((
            node: entrance.nodeId,
            point: null,
            arcs: const [],
            evidence: entrance.evidence,
          ));
        }
      }
      if (starts.isEmpty) {
        throw const CampusRoutingException(
          'The starting place has no mapped walking approach.',
        );
      }
    } else if (origin.nodeId != null) {
      if (!policy._permitsEvidence(origin.evidence)) {
        throw const CampusRoutingException(
          'This starting approach is unavailable for live guidance.',
        );
      }
      starts.add((
        node: origin.nodeId!,
        point: null,
        arcs: const [],
        evidence: origin.evidence,
      ));
    } else if (origin.point case final point?) {
      final bounds = data.cameraBounds;
      if (point.longitude < bounds.first.longitude ||
          point.longitude > bounds.last.longitude ||
          point.latitude < bounds.first.latitude ||
          point.latitude > bounds.last.latitude) {
        throw const CampusRoutingException(
          'You are outside the campus map area. Choose a starting entrance.',
        );
      }
      // This tolerance accommodates location noise, not permission to cross a
      // wall. Never draw or route a lateral connector from GPS to the path.
      final matches = <({PedestrianEdge edge, LineProjection snap})>[];
      for (final edge in data.edges.values) {
        if (!policy.permits(edge)) continue;
        final snap = projectOnLine(point, edge.points);
        final tolerance = origin.accuracy == null ? 5.0 : 8.0;
        final radius =
            edge.snapRadius ??
            (data.fixture || origin.accuracy == null ? tolerance : 0.0);
        if (snap.distance > tolerance || snap.distance > radius) continue;
        if (crossesCampusBuilding(data.buildings, point, snap.point)) continue;
        matches.add((edge: edge, snap: snap));
      }
      matches.sort((a, b) {
        final order = a.snap.distance.compareTo(b.snap.distance);
        return order == 0 ? a.edge.id.compareTo(b.edge.id) : order;
      });
      if (matches.isNotEmpty && origin.accuracy != null) {
        final nearest = matches.first;
        final ambiguous = matches
            .skip(1)
            .any(
              (match) =>
                  (match.edge.level != nearest.edge.level ||
                      match.snap.distance <= nearest.snap.distance + 1) &&
                  !samePathJunction(
                    data,
                    nearest.edge,
                    match.edge,
                    nearest.snap,
                    match.snap,
                  ),
            );
        if (ambiguous) {
          throw const CampusRoutingException(
            'Several levels or paths are close to this location. Choose your approach on the map.',
          );
        }
      }
      for (final match in matches) {
        final edge = match.edge;
        final snap = match.snap;
        if (snap.distance > matches.first.snap.distance + 1) break;
        if (edge.level != matches.first.edge.level) continue;
        final arcs = <RouteArc>[
          RouteArc(
            edge,
            '@origin',
            edge.to,
            sliceLine(edge.points, snap.along, edge.distance),
          ),
          if (edge.bidirectional)
            RouteArc(
              edge,
              '@origin',
              edge.from,
              sliceLine(edge.points, 0, snap.along).reversed.toList(),
            ),
        ];
        starts.add((
          node: '@origin',
          point: snap.point,
          arcs: arcs,
          evidence: edge.evidence,
        ));
      }
      if (starts.isEmpty) {
        throw const CampusRoutingException(
          'No supported walkway is close enough to match this location. Choose a mapped approach or press and hold on a walking path.',
        );
      }
    } else {
      throw const CampusRoutingException('Choose your starting point.');
    }
    CampusRoute? best;
    for (final start in starts) {
      for (final entrance in targets) {
        final route = find(
          data,
          start.node,
          entrance.nodeId,
          policy: policy,
          extraArcs: start.arcs,
          virtualStart: start.point,
          excludedEdges: excludedEdges,
        );
        if (route != null && (best == null || route.cost < best.cost)) {
          best = CampusRoute(
            arcs: route.arcs,
            start: route.start,
            end: route.end,
            entranceId: entrance.id,
            departureEvidence: start.evidence,
            arrivalType: entrance.type,
            arrivalEvidence: entrance.evidence,
            arrivalAccessibility: entrance.accessibility,
            cost: route.cost,
          );
        }
      }
    }
    if (best == null) {
      throw const CampusRoutingException(
        'No connected walking route is available with these preferences. Try another entrance or starting point.',
      );
    }
    return best;
  }

  List<CampusRoute> planOptions(
    CampusData data,
    RouteOrigin origin,
    CampusDestination destination, {
    WalkingPolicy policy = const WalkingPolicy(),
    String? entranceId,
  }) {
    final primary = plan(
      data,
      origin,
      destination,
      policy: policy,
      entranceId: entranceId,
    );
    final alternatives = <CampusRoute>[];
    for (final edgeId in primary.arcs.map((a) => a.edge.id).toSet()) {
      try {
        final candidate = plan(
          data,
          origin,
          destination,
          policy: policy,
          entranceId: primary.entranceId,
          excludedEdges: {edgeId},
        );
        if (candidate.distance <= primary.distance * 1.5 &&
            _meaningfullyDifferent(primary, candidate) &&
            alternatives.every((a) => _meaningfullyDifferent(a, candidate))) {
          alternatives.add(candidate);
        }
      } on CampusRoutingException {
        // The removed edge may be the only permitted connection.
      }
    }
    alternatives.sort((a, b) => a.cost.compareTo(b.cost));
    return List.unmodifiable([primary, ...alternatives.take(2)]);
  }

  bool _meaningfullyDifferent(CampusRoute first, CampusRoute second) {
    final used = first.arcs.map((a) => a.edge.id).toSet();
    final distinct = second.arcs.where((a) => !used.contains(a.edge.id));
    final differentDistance = distinct.fold(0.0, (sum, a) => sum + a.distance);
    return differentDistance >= 15 &&
        differentDistance >= second.distance * .15;
  }
}

class _Entry {
  const _Entry(this.node, this.priority, this.cost);
  final String node;
  final double priority, cost;
}

class _MinHeap {
  final _items = <_Entry>[];
  bool get isNotEmpty => _items.isNotEmpty;
  bool _less(_Entry a, _Entry b) =>
      a.priority < b.priority ||
      (a.priority == b.priority && a.node.compareTo(b.node) < 0);
  void add(_Entry entry) {
    _items.add(entry);
    var i = _items.length - 1;
    while (i > 0) {
      final parent = (i - 1) ~/ 2;
      if (!_less(_items[i], _items[parent])) break;
      final swap = _items[parent];
      _items[parent] = _items[i];
      _items[i] = swap;
      i = parent;
    }
  }

  _Entry remove() {
    final first = _items.first, last = _items.removeLast();
    if (_items.isEmpty) return first;
    _items[0] = last;
    var i = 0;
    while (i * 2 + 1 < _items.length) {
      var child = i * 2 + 1;
      if (child + 1 < _items.length &&
          _less(_items[child + 1], _items[child])) {
        child++;
      }
      if (!_less(_items[child], _items[i])) break;
      final swap = _items[i];
      _items[i] = _items[child];
      _items[child] = swap;
      i = child;
    }
    return first;
  }
}
