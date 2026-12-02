import 'package:balamandian/domain/models/campus/campus_data.dart';
import 'package:balamandian/ui/map/mapbox/campus_building_match.dart';
import 'package:flutter_test/flutter_test.dart';

List<List<double>> rectangle(
  double west,
  double south,
  double east,
  double north,
) => [
  [west, south],
  [east, south],
  [east, north],
  [west, north],
  [west, south],
];

Json footprint(List<List<double>> exterior, [List<List<double>>? hole]) => {
  'type': 'Polygon',
  'coordinates': [exterior, ?hole],
};

Json section(String id, Json geometry) => {
  'type': 'Feature',
  'properties': <String, Object?>{'building_id': id},
  'geometry': geometry,
};

void main() {
  test('Matches either visible native wing to the same building', () {
    final first = footprint(rectangle(1, 1, 2, 2));
    final second = footprint(rectangle(2, 2, 3, 3));
    final match = CampusBuildingMatch(
      featureCollection([
        section('complex', first),
        section('complex', second),
        section('neighbor', footprint(rectangle(3, 2, 4, 3))),
      ]),
    );
    expect(match.buildingFor(first), 'complex');
    expect(match.buildingFor(second), 'complex');
    expect(
      match.buildingFor({
        'type': 'MultiPolygon',
        'coordinates': [first['coordinates'], second['coordinates']],
      }),
      'complex',
    );
    expect(match.buildingFor(footprint(rectangle(2.5, 2, 3.5, 3))), isNull);
    expect(match.buildingFor(footprint(rectangle(2, 2, 3.25, 3))), isNull);
  });

  test('Leaves a courtyard or unsupported geometry unassociated', () {
    final match = CampusBuildingMatch(
      featureCollection([
        section(
          'courtyard',
          footprint(rectangle(1, 1, 5, 5), rectangle(2, 2, 4, 4)),
        ),
      ]),
    );
    expect(match.buildingFor(footprint(rectangle(2.1, 2.1, 3.8, 3.8))), isNull);
    expect(
      match.buildingFor({
        'type': 'Point',
        'coordinates': [1.5, 1.5],
      }),
      isNull,
    );
  });

  test(
    'A reviewed overlap still rejects a compound with a competing owner',
    () {
      final reviewed = section('reviewed', footprint(rectangle(1, 1, 3, 3)));
      reviewed['properties']['standard_min_cover'] = .55;
      final match = CampusBuildingMatch(
        featureCollection([
          reviewed,
          section('neighbor', footprint(rectangle(4, 1, 5, 3))),
        ]),
      );
      final roof = footprint(rectangle(1, 1, 4.2, 3));
      expect(match.buildingFor(roof), 'reviewed');
      expect(
        match.buildingForParts([roof, footprint(rectangle(4, 1, 5, 3))]),
        isNull,
      );
    },
  );

  test('Small native fragments are weighted by their size', () {
    final large = footprint(rectangle(1, 1, 5, 5));
    final small = footprint(rectangle(5, 1, 5.5, 1.5));
    final match = CampusBuildingMatch(
      featureCollection([section('large', large), section('small', small)]),
    );
    expect(match.buildingForParts([large, small]), 'large');
  });
}
