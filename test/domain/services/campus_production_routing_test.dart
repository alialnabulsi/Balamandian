import 'dart:convert';

import 'package:balamandian/data/services/campus_dataset_service.dart';
import 'package:balamandian/domain/models/campus/campus_data.dart';
import 'package:balamandian/domain/models/campus/campus_route.dart';
import 'package:balamandian/domain/models/campus/geo_point.dart';
import 'package:balamandian/domain/services/campus_routing_geometry.dart';
import 'package:balamandian/domain/services/campus_routing_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../campus_test_support.dart';

void main() {
  final data = CampusDatasetService().parse(campusDocuments(fixture: false));
  const routing = CampusRoutingService();
  const gate = RouteOrigin.node('walk-main-gate-court');
  CampusDestination place(String id) => data.destinations[id]!;
  final library = place('uob-survey-b09-place');
  final engineering = place('uob-survey-b16-place');

  test('A* matches an independent distance scan on the production graph', () {
    for (final policy in [
      const WalkingPolicy(),
      const WalkingPolicy(preferPedestrian: true),
      const WalkingPolicy(avoidStairs: true, preferPedestrian: true),
      const WalkingPolicy(allowProvisional: false),
    ]) {
      for (final start in data.nodes.keys) {
        final expected = dijkstra(data, start, policy);
        for (final target in data.nodes.keys) {
          final path = routing.find(data, start, target, policy: policy);
          final cost = expected[target];
          expect(
            path?.cost,
            cost == null ? isNull : closeTo(cost, 1e-6),
            reason: '$start to $target',
          );
        }
      }
    }
  });

  test('All catalog pairs use the best reachable departure and arrival', () {
    final approaches = {
      for (final place in data.destinations.values)
        place.id: place.entranceIds.map((id) => data.entrances[id]!).toList(),
    };
    final distances = {
      for (final entrance in data.entrances.values)
        entrance.nodeId: dijkstra(data, entrance.nodeId, const WalkingPolicy()),
    };
    var previews = 0;
    for (final from in data.destinations.values) {
      for (final to in data.destinations.values) {
        if (from.id == to.id) continue;
        final expected = [
          for (final a in approaches[from.id]!)
            for (final b in approaches[to.id]!) ?distances[a.nodeId]![b.nodeId],
        ]..sort();
        final origin = RouteOrigin.destination(from.id);
        final reason = '${from.name} to ${to.name}';
        if (expected.isEmpty) {
          expect(
            () => routing.plan(data, origin, to),
            throwsA(isA<CampusRoutingException>()),
            reason: reason,
          );
        } else {
          previews++;
          final route = routing.plan(data, origin, to);
          expect(route.cost, closeTo(expected.first, 1e-6), reason: reason);
          expect(route.distance, closeTo(lineLength(route.points), 1e-6));
          expect(route.provisional, isTrue);
        }
      }
    }
    expect(previews, 142);
  });

  test('Supported campus pairs are provisional and unreachable pairs stay separate', () {
    for (final (start, target) in [
      (gate, library),
      (gate, engineering),
      (
        const RouteOrigin.node('walk-engineering-west'),
        place('uob-survey-b19-place'),
      ),
      (
        const RouteOrigin.node('walk-library-front'),
        place('uob-survey-b18-place'),
      ),
      (gate, place('uob-survey-b06-place')),
    ]) {
      final route = routing.plan(data, start, target);
      expect(route.distance, greaterThan(20));
      expect(route.provisional, isTrue);
      expect(route.accessibilityVerified, isFalse);
      expect(
        () => routing.plan(
          data,
          start,
          target,
          policy: const WalkingPolicy(allowProvisional: false),
        ),
        throwsA(isA<CampusRoutingException>()),
      );
    }
    for (final target in [
      place('uob-west-access-gate-place'),
      place('uob-survey-b43-place'),
      place('uob-survey-b07-place'),
      place('uob-survey-b17-place'),
    ]) {
      expect(
        () => routing.plan(data, gate, target),
        throwsA(isA<CampusRoutingException>()),
      );
    }
  });

  test('Best approach, independent alternatives, and mapped stairs', () {
    final automatic = routing.plan(data, gate, engineering);
    const track = RouteOrigin.node('walk-track-northwest');
    final steps = routing.plan(
      data,
      track,
      engineering,
      entranceId: 'arrival-engineering-upper',
    );
    expect(automatic.entranceId, isNot(steps.entranceId));
    expect(steps.arcs.any((a) => a.edge.type == 'stairs'), isTrue);
    expect(
      () => routing.plan(
        data,
        track,
        engineering,
        entranceId: 'arrival-engineering-upper',
        policy: const WalkingPolicy(avoidStairs: true),
      ),
      throwsA(isA<CampusRoutingException>()),
    );
    final avoid = routing.plan(
      data,
      gate,
      engineering,
      policy: const WalkingPolicy(avoidStairs: true),
    );
    expect(avoid.arcs.every((a) => a.edge.type != 'stairs'), isTrue);
    expect(avoid.arcs.any((a) => a.edge.type == 'plaza'), isTrue);

    final alternatives = routing.planOptions(
      data,
      track,
      place('uob-athletics-track-place'),
      entranceId: 'arrival-track-south',
    );
    expect(alternatives, hasLength(2));
    expect(alternatives.first.distance, lessThan(alternatives.last.distance));
    for (final route in alternatives) {
      expect(route.entranceId, 'arrival-track-south');
      final nodes = route.arcs.map((arc) => arc.from);
      expect(nodes.toSet(), hasLength(nodes.length));
      expect(route.arcs.every((arc) => !arc.edge.restricted), isTrue);
    }
  });

  test('GPS snap stays outdoors and rejects weak fixes', () {
    final edge = data.edges['walk-library-front-west']!;
    final midpoint = edge.points.first.interpolate(edge.points[1], .5);
    final route = routing.plan(
      data,
      RouteOrigin.point(midpoint, accuracy: 4),
      library,
    );
    expect(route.start.distanceTo(midpoint), lessThan(.1));
    final manual = routing.plan(data, RouteOrigin.point(midpoint), library);
    expect(manual.start.distanceTo(midpoint), lessThan(.1));
    expect(
      () => routing.plan(
        data,
        RouteOrigin.point(midpoint, accuracy: 80),
        library,
      ),
      throwsA(isA<CampusRoutingException>()),
    );
    expect(
      crossesCampusBuilding(data.buildings, library.point, midpoint),
      isTrue,
    );
    expect(
      () => routing.plan(
        data,
        RouteOrigin.point(library.point, accuracy: 4),
        library,
      ),
      throwsA(isA<CampusRoutingException>()),
    );
  });

  test('GPS previews work from representative points in all four areas', () {
    final plaza =
        data.edges['walk-library-engineering-plaza-plaza-north-plaza-south']!;
    for (final (point, target) in [
      (data.nodes['walk-plaza-north']!.point, library),
      (plaza.points.first.interpolate(plaza.points.last, .5), library),
      (
        data.nodes['walk-track-northeast']!.point,
        place('uob-green-field-place'),
      ),
      (data.nodes['walk-parking-drive']!.point, place('uob-survey-b43-place')),
      (
        data.nodes['walk-parking-south-apron']!.point,
        place('uob-southwest-parking-place'),
      ),
    ]) {
      final route = routing.plan(
        data,
        RouteOrigin.point(point, accuracy: 3),
        target,
      );
      expect(route.start.distanceTo(point), lessThan(.5), reason: target.name);
      expect(route.distance, greaterThan(0), reason: target.name);
    }
  });

  test(
    'GPS refuses to guess between coincident routes on different levels',
    () {
      final documents = campusDocuments(fixture: false);
      final nodes = jsonDecode(documents['pedestrian_nodes']!) as Json;
      final edges = jsonDecode(documents['pedestrian_edges']!) as Json;
      final ground = data.edges['walk-library-front-west']!;
      for (final endpoint in [ground.from, ground.to]) {
        final original = (nodes['features'] as List).singleWhere(
          (feature) => feature['properties']['id'] == endpoint,
        ) as Json;
        (nodes['features'] as List).add({
          ...original,
          'properties': {
            ...original['properties'] as Json,
            'id': 'upper-$endpoint',
          },
        });
      }
      final original = (edges['features'] as List).singleWhere(
        (feature) => feature['properties']['id'] == ground.id,
      ) as Json;
      (edges['features'] as List).add({
        ...original,
        'properties': {
          ...original['properties'] as Json,
          'id': 'upper-${ground.id}',
          'from': 'upper-${ground.from}',
          'to': 'upper-${ground.to}',
          'level': 1,
        },
      });
      documents['pedestrian_nodes'] = jsonEncode(nodes);
      documents['pedestrian_edges'] = jsonEncode(edges);
      final layered = CampusDatasetService().parse(documents);
      final point = ground.points.first.interpolate(ground.points[1], .5);
      expect(
        () => routing.plan(
          layered,
          RouteOrigin.point(point, accuracy: 3),
          library,
        ),
        throwsA(
          isA<CampusRoutingException>().having(
            (error) => error.message,
            'message',
            contains('Several levels'),
          ),
        ),
      );
    },
  );
}

Map<String, double> dijkstra(
  CampusData data,
  String start,
  WalkingPolicy policy,
) {
  final distances = <String, double>{start: 0};
  final unvisited = data.nodes.keys.toSet();
  final edges = data.edges.values.where(policy.permits).toList();
  while (unvisited.isNotEmpty) {
    final reachable = unvisited.where(distances.containsKey);
    if (reachable.isEmpty) break;
    final current = reachable.reduce(
      (a, b) => distances[a]! < distances[b]! ? a : b,
    );
    unvisited.remove(current);
    for (final edge in edges) {
      final next = switch (current) {
        _ when current == edge.from => edge.to,
        _ when current == edge.to && edge.bidirectional => edge.from,
        _ => null,
      };
      if (!unvisited.contains(next)) continue;
      final distance =
          distances[current]! + edge.distance + policy.penalty(edge);
      if (distance < (distances[next] ?? double.infinity)) {
        distances[next!] = distance;
      }
    }
  }
  return distances;
}
