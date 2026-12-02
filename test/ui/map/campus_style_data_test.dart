import 'dart:convert';

import 'package:balamandian/data/services/campus_dataset_service.dart';
import 'package:balamandian/ui/map/mapbox/campus_cartography.dart';
import 'package:balamandian/ui/map/mapbox/campus_site_layers.dart';
import 'package:balamandian/ui/map/mapbox/campus_style_data.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../campus_test_support.dart';

void main() {
  test('No clip or custom extrusion activates before explicit approval', () {
    final documents = campusDocuments();
    final replacements =
        jsonDecode(documents['replacement_areas']!) as Map<String, dynamic>;
    replacements['features'][0]['properties']['approved'] = false;
    documents['replacement_areas'] = jsonEncode(replacements);
    final data = CampusDatasetService().parse(documents);
    expect(CampusStyleData.clips(data)['features'], isEmpty);
    expect(CampusStyleData.approvedBuildings(data)['features'], isEmpty);
    expect(CampusStyleData.destinations(data)['features'], hasLength(4));
  });
  test('Approved custom geometry and replacement masks remain separate', () {
    final data = campusFixture();
    final geometry = CampusStyleData.approvedBuildings(
      data,
    )['features'][0]['geometry'];
    final clip = CampusStyleData.clips(data)['features'][0]['geometry'];
    expect(geometry, isNot(equals(clip)));
    final extrusion = CampusStyleData.overlayLayers.firstWhere(
      (layer) => layer['id'] == 'campus-buildings',
    );
    expect(extrusion['paint']['fill-extrusion-height'], ['get', 'height']);
    expect(extrusion['paint']['fill-extrusion-base'], ['get', 'base_height']);
    expect(
      extrusion['paint']['fill-extrusion-color'],
      CampusStyleData.buildingColor,
    );
    expect(
      CampusStyleData.overlayLayers.where(
        (layer) => layer['type'] == 'fill-extrusion',
      ),
      hasLength(1),
    );
  });

  test('Production extrudes create and approved replace decisions only', () {
    final data = CampusDatasetService().parse(campusDocuments(fixture: false));
    final extrusions =
        CampusStyleData.approvedBuildings(data)['features'] as List;
    final clips = CampusStyleData.clips(data)['features'] as List;
    expect(
      extrusions.map((f) => f['id']).toSet(),
      hasLength(extrusions.length),
    );
    expect(extrusions.every((f) => f['id'] == f['properties']['id']), isTrue);
    final clippedIds = clips.map((f) => f['properties']['building_id']).toSet();
    expect(extrusions.map((f) => f['properties']['render']).toSet(), {
      'create',
      'replace',
    });
    expect(
      extrusions
          .where((f) => f['properties']['render'] == 'replace')
          .map((f) => f['properties']['building_id'])
          .toSet(),
      clippedIds,
    );
    expect(
      extrusions.any((f) => f['properties']['building_id'] == 'uob-survey-b42'),
      isTrue,
    );
  });

  test(
    'Destination hierarchy keeps search results selectable at every zoom',
    () {
      final data = CampusDatasetService().parse(
        campusDocuments(fixture: false),
      );
      final features = CampusStyleData.destinations(data)['features'] as List;
      final properties = {
        for (final feature in features)
          feature['properties']['id'] as String: feature['properties'] as Map,
      };
      final campus = properties['uob-campus']!;
      final gate = properties['uob-main-gate-place']!;
      final library = properties['uob-survey-b09-place']!;
      final engineering = properties['uob-survey-b16-place']!;
      final parking = properties['uob-west-approach-parking-place']!;
      final local = properties['uob-survey-b34-place']!;
      final approximate = properties['uob-survey-b41-place']!;
      final priorities = [
        for (final item in [
          campus,
          gate,
          library,
          engineering,
          parking,
          local,
          approximate,
        ])
          item['priority'] as int,
      ];
      expect(priorities, orderedEquals(priorities.toSet().toList()..sort()));
      expect(library['label'], 'Issam Fares Library');
      expect(
        features.where(
          (f) => f['properties']['label'] == 'Lady of Balamand High School',
        ),
        hasLength(1),
      );
      for (final id in [
        CampusStyleData.destinationsLayer,
        CampusStyleData.selectedDestinationLayer,
      ]) {
        final layer = CampusStyleData.overlayLayers.singleWhere(
          (l) => l['id'] == id,
        );
        final selected = id == CampusStyleData.selectedDestinationLayer;
        expect(layer['layout']['icon-allow-overlap'], selected);
        expect(layer['layout']['text-field'], ['get', 'label']);
        expect(layer['minzoom'], isNull);
        expect(
          layer['filter'],
          selected
              ? CampusCartography.selectedFilter(null)
              : CampusCartography.destinationFilter(null),
        );
      }
      expect(properties.keys, unorderedEquals(data.destinations.keys));
    },
  );

  test(
    'Vegetation and local surfaces use native layers at their own scales',
    () {
      final layers = {
        for (final layer in CampusSiteLayers.layers) layer['id']: layer,
      };
      expect(
        layers['campus-site-greenspace']!['minzoom'],
        CampusCartography.minimumZoom,
      );
      expect(
        layers['campus-site-road']!['minzoom'],
        lessThan(layers['campus-site-walkway']!['minzoom']),
      );
      expect(
        layers['campus-site-stairs']!['minzoom'],
        greaterThan(CampusCartography.treeZoom),
      );
      expect(
        layers.values.where((layer) => layer['type'] == 'circle'),
        isEmpty,
      );
    },
  );
}
