import 'dart:convert';

import 'package:balamandian/data/repositories/campus_location_repository.dart';
import 'package:balamandian/data/repositories/campus_repository.dart';
import 'package:balamandian/data/services/campus_location_service.dart';
import 'package:balamandian/ui/core/themes/app_theme.dart';
import 'package:balamandian/ui/map/mapbox/campus_building_match.dart';
import 'package:balamandian/ui/map/mapbox/campus_map_configuration.dart';
import 'package:balamandian/ui/map/mapbox/mapbox_campus_adapter.dart';
import 'package:balamandian/ui/map/mapbox/mapbox_campus_surface.dart';
import 'package:balamandian/ui/map/view_models/campus_map_view_model.dart';
import 'package:balamandian/ui/map/widgets/campus_map_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart' as mb;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized()
          .shouldPropagateDevicePointerEvents =
      true;
  testWidgets('Production Standard and owned building selection', (
    tester,
  ) async {
    expect(CampusMapConfiguration.configured, isTrue);
    CampusMapConfiguration.initialize();
    final model = CampusMapViewModel(
      repository: AssetCampusRepository(read: rootBundle.loadString),
      location: CampusLocationRepository(ForegroundCampusLocationService()),
    );
    await model.load();
    final dark = ValueNotifier(false);
    addTearDown(dark.dispose);
    addTearDown(model.dispose);
    MapboxCampusAdapter? adapter;
    var installations = 0;
    await tester.pumpWidget(
      ValueListenableBuilder(
        valueListenable: dark,
        builder: (context, isDark, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: isDark ? appDarkTheme : appTheme,
          home: Scaffold(
            body: CampusMapScreen(
              model: model,
              surfaceBuilder: (context, top, bottom) => MapboxCampusSurface(
                model: model,
                topPadding: top,
                bottomPadding: bottom,
                onReady: (value) {
                  adapter = value;
                  installations++;
                },
              ),
            ),
          ),
        ),
      ),
    );
    await const MethodChannel('balamandian/splash')
        .invokeMethod<void>('reveal');

    Future<void> frames([int milliseconds = 300]) async {
      for (var elapsed = 0; elapsed < milliseconds; elapsed += 100) {
        await tester.pump(const Duration(milliseconds: 100));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
      }
    }

    Future<void> until(Future<bool> Function() condition, String reason) async {
      final deadline = DateTime.now().add(const Duration(seconds: 24));
      while (DateTime.now().isBefore(deadline)) {
        await frames();
        if (await condition()) return;
      }
      fail(reason);
    }

    Future<void> capture(String name) async {
      await frames(800);
      debugPrint('CAMPUS_RENDER_CAPTURE $name');
      await frames(1300);
    }

    await until(
      () async => adapter != null,
      'The Standard style must install.',
    );
    final map = adapter!.map;
    const library = 'uob-survey-b09';
    const zakhem = 'uob-survey-b18';
    const tower = 'uob-survey-b42';
    const gym = 'uob-survey-b06';
    final match = CampusBuildingMatch(model.data!.buildings);

    Future<void> camera(
      String id, {
      double pitch = 0,
      double bearing = 0,
      double zoom = 17.9,
    }) async {
      final destination = model.data!.destinations['$id-place']!;
      await map.setCamera(
        mb.CameraOptions(
          center: adapter!.point(destination.point),
          zoom: zoom,
          pitch: pitch,
          bearing: bearing,
          padding: mb.MbxEdgeInsets(top: 0, left: 0, bottom: 0, right: 0),
        ),
      );
      await frames(800);
    }

    Future<void> tapBuilding(String id) async {
      final target = model.data!.destinations['$id-place']!;
      final pixel = await map.pixelForCoordinate(adapter!.point(target.point));
      final onScreen =
          tester.getTopLeft(find.byType(mb.MapWidget)) +
          Offset(pixel.x, pixel.y);
      final ratio = tester.view.devicePixelRatio;
      // The host sends an Android touch at this screen position.
      debugPrint(
        'CAMPUS_RENDER_TAP ${(onScreen.dx * ratio).round()} ${(onScreen.dy * ratio).round()}',
      );
    }

    Future<List<mb.FeaturesetFeature>> native(String building) async =>
        (await map.queryRenderedFeaturesForFeatureset(
          featureset: mb.StandardBuildings(),
        )).where((f) => match.buildingFor(f.geometry) == building).toList();

    Future<bool> nativeSelected(String building) async {
      for (final part in await native(building)) {
        if (part.id != null &&
            (await map.getFeatureStateForFeaturesetFeature(part))['select'] ==
                true) {
          return true;
        }
      }
      return false;
    }

    Future<bool> customSelected(String feature) async {
      final state = await map.getFeatureState(
        'campus-buildings',
        null,
        feature,
      );
      return (jsonDecode(state) as Map)['selected'] == true;
    }

    expect(await map.styleLayerExists('campus-selected'), isFalse);
    expect(await map.styleLayerExists('campus-footprint-selection'), isFalse);
    await camera(library);
    await tester.tap(find.byTooltip('Search campus'));
    await frames();
    await tester.enterText(find.byType(TextField), 'Main Campus Library');
    await frames();
    await tester.tap(find.text('Issam Fares Library Learning Center'));
    await frames(900);
    expect(model.selected?.buildingId, library);
    expect(await nativeSelected(library), isFalse);
    await capture('01-library-pin-2d');
    await tester.tap(find.byTooltip('Close map panel'));

    await camera(zakhem);
    await until(
      () async => (await native(zakhem)).isNotEmpty,
      'Zakhem must have identifiable Standard geometry.',
    );
    await tester.tap(find.byTooltip('Search campus'));
    await frames();
    await tester.enterText(find.byType(TextField), 'Zakhem');
    await frames();
    await tester.tap(find.text('Zakhem Building'));
    await until(
      () => nativeSelected(zakhem),
      'Search must select the visible native roof.',
    );
    await capture('02-zakhem-search-2d');
    await camera(zakhem, pitch: 52, bearing: 37);
    await until(
      () => nativeSelected(zakhem),
      'Native selection must survive rotation and pitch.',
    );
    await capture('03-zakhem-rotated-3d');
    dark.value = true;
    await frames(1500);
    expect(await nativeSelected(zakhem), isTrue);
    await capture('03a-zakhem-night-3d');
    dark.value = false;
    await tester.tap(find.byTooltip('Close map panel'));
    await until(
      () async => !await nativeSelected(zakhem),
      'Deselect must clear Standard feature state.',
    );
    await camera(zakhem, zoom: 17.2);
    await tapBuilding(zakhem);
    await until(
      () async =>
          model.selected?.buildingId == zakhem && await nativeSelected(zakhem),
      'A device tap must select the visible Standard Zakhem Building.',
    );
    await tester.tap(find.byTooltip('Close map panel'));
    await frames(1200);

    await camera(tower, zoom: 17.2);
    final target = model.data!.destinations['$tower-place']!;
    await until(() async {
      final pixel = await map.pixelForCoordinate(adapter!.point(target.point));
      final hits = await map.queryRenderedFeatures(
        mb.RenderedQueryGeometry.fromScreenCoordinate(pixel),
        mb.RenderedQueryOptions(layerIds: ['campus-buildings'], filter: null),
      );
      return hits.any((feature) {
        final properties = feature?.queriedFeature.feature['properties'];
        return properties is Map && properties['building_id'] == tower;
      });
    }, 'The owned Faculty Tower must be rendered at its real footprint.');
    await tapBuilding(tower);
    await until(
      () async =>
          model.selected?.buildingId == tower && await customSelected(tower),
      'A native tap must select the visible Faculty Tower extrusion.',
    );
    expect(model.selected?.buildingId, tower);
    await camera(tower);
    await capture('04a-tower-tap-2d');
    await camera(tower, pitch: 52, bearing: -28);
    await capture('04-tower-tap-day-3d');
    dark.value = true;
    await frames(1500);
    expect(await customSelected(tower), isTrue);
    await capture('05-tower-night-3d');
    final before = installations;
    await adapter!.reload();
    await until(
      () async => installations > before && await customSelected(tower),
      'Map style reload must reapply custom section state.',
    );
    await tester.tap(find.byTooltip('Close map panel'));
    await until(
      () async => !await customSelected(tower),
      'Deselect must clear owned feature state.',
    );

    dark.value = false;
    await camera(gym, pitch: 45, bearing: 28);
    await map.setStyleLayerProperty('campus-buildings', 'visibility', 'none');
    await map.setStyleLayerProperty('campus-clip', 'visibility', 'none');
    await frames(1300);
    final originalGym = await native(gym);
    debugPrint(
      'CAMPUS_RENDER_CLIP before ${jsonEncode(originalGym.map((f) => f.properties).toList())}',
    );
    await capture('06-gymnasium-unclipped-control-3d');
    await map.setStyleLayerProperty('campus-clip', 'visibility', 'visible');
    await map.setStyleLayerProperty(
      'campus-buildings',
      'visibility',
      'visible',
    );
    await model.selectBuilding(gym);
    await until(
      () => customSelected(gym),
      'The approved replacement must use owned feature state.',
    );
    final vendorGym = await native(gym);
    expect(vendorGym, isEmpty);
    debugPrint(
      'CAMPUS_RENDER_CLIP after ${jsonEncode(vendorGym.map((f) => f.properties).toList())}',
    );
    await capture('07-gymnasium-replacement-3d');
    await camera(gym);
    await capture('08-gymnasium-replacement-2d');
    expect(await customSelected(gym), isTrue);
    await model.selectBuilding(zakhem);
    await camera(zakhem);
    final nativeInstallation = installations;
    await adapter!.reload();
    await until(
      () async =>
          installations > nativeInstallation && await nativeSelected(zakhem),
      'Map style reload must reapply Standard feature state.',
    );
    expect(model.mapError, isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
