import 'dart:convert';

import 'package:balamandian/data/repositories/campus_location_repository.dart';
import 'package:balamandian/data/repositories/campus_repository.dart';
import 'package:balamandian/data/services/campus_location_service.dart';
import 'package:balamandian/ui/core/themes/app_theme.dart';
import 'package:balamandian/ui/map/mapbox/campus_cartography.dart';
import 'package:balamandian/ui/map/mapbox/campus_map_configuration.dart';
import 'package:balamandian/ui/map/mapbox/campus_style_data.dart';
import 'package:balamandian/ui/map/mapbox/mapbox_campus_adapter.dart';
import 'package:balamandian/ui/map/mapbox/mapbox_campus_surface.dart';
import 'package:balamandian/ui/map/view_models/campus_map_view_model.dart';
import 'package:balamandian/ui/map/widgets/campus_map_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart' as mb;

class _MapTimings implements mb.PerformanceStatisticsListener {
  final samples = <Map<String, num?>>[];

  @override
  void onPerformanceStatisticsCollected(mb.PerformanceStatistics statistics) {
    samples.add({
      'median_ms': statistics.mapRenderDurationStatistics.medianMillis,
      'max_ms': statistics.mapRenderDurationStatistics.maxMillis,
      'draw_calls': statistics.cumulativeStatistics?.drawCalls,
      'vertex_bytes': statistics.cumulativeStatistics?.vertexBytes,
    });
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized()
    ..shouldPropagateDevicePointerEvents = true;
  testWidgets('Campus environmental rendering on Android', (tester) async {
    const before = bool.fromEnvironment('CAMPUS_ENVIRONMENT_BASELINE');
    const prefix = before ? 'before' : 'after';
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

    Future<void> frames(int count) async {
      for (var index = 0; index < count; index++) {
        await tester.pump(const Duration(milliseconds: 100));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
      }
    }

    for (var attempt = 0; attempt < 180 && adapter == null; attempt++) {
      await frames(1);
    }
    expect(adapter, isNotNull, reason: model.mapError);
    final map = adapter!.map;

    mb.CameraOptions view(
      String id,
      double pitch,
      double zoom,
      double bearing,
    ) => mb.CameraOptions(
      center: adapter!.point(model.data!.destinations['$id-place']!.point),
      pitch: pitch,
      zoom: zoom,
      bearing: bearing,
      padding: mb.MbxEdgeInsets(top: 0, left: 0, bottom: 0, right: 0),
    );

    Future<void> capture(String name, mb.CameraOptions camera) async {
      await map.setCamera(camera);
      await frames(13);
      final actual = await map.getCameraState();
      if ((actual.zoom - camera.zoom!).abs() > .01 ||
          (actual.pitch - camera.pitch!).abs() > .1) {
        await map.setCamera(camera);
        await frames(8);
      }
      debugPrint('CAMPUS_RENDER_CAPTURE $prefix-$name');
      await frames(10);
    }

    const library = 'uob-survey-b09';
    const trees = 'campus-tree-models';
    const crowns = 'campus-tree-crowns';
    Future<bool> visible(String layer) async =>
        (await map.getStyleLayerProperty(layer, 'visibility')).value != 'none';

    Future<Set<String>> renderedDestinations(String layer) async {
      final size = tester.getSize(find.byType(mb.MapWidget));
      final hits = await map.queryRenderedFeatures(
        mb.RenderedQueryGeometry.fromScreenBox(
          mb.ScreenBox(
            min: mb.ScreenCoordinate(x: 0, y: 0),
            max: mb.ScreenCoordinate(x: size.width, y: size.height),
          ),
        ),
        mb.RenderedQueryOptions(layerIds: [layer], filter: null),
      );
      return {
        for (final hit in hits)
          if (hit?.queriedFeature.feature['properties'] case {'id': String id})
            id,
      };
    }

    if (!before) {
      await capture('campus-overview', view(library, 45, 15.6, 0));
      expect(
        await renderedDestinations(CampusStyleData.destinationsLayer),
        allOf(
          isNotEmpty,
          everyElement(isIn(['uob-campus', 'uob-main-gate-place'])),
        ),
      );
      await capture('below-tree-zoom', view(library, 52, 17.7, 37));
      expect(
        await renderedDestinations(CampusStyleData.destinationsLayer),
        contains('$library-place'),
      );
      expect(
        await renderedDestinations(CampusStyleData.destinationsLayer),
        isNot(contains('uob-west-access-gate-place')),
      );
      await capture('above-tree-zoom', view(library, 52, 17.85, 37));
    }
    final timings = _MapTimings();
    await capture('core-3d', view(library, 52, 17.9, 37));
    if (!before) {
      expect(await map.styleLayerExists(trees), isTrue);
      expect(await visible(trees), isTrue);
      expect(await map.styleLayerExists(crowns), isFalse);
      expect(
        (await map.getStyleLayerProperty(trees, 'minzoom')).value,
        closeTo(CampusCartography.treeZoom, .001),
      );
    }
    // The SDK performance sampler is confined to this device diagnostic.
    // ignore: experimental_member_use
    map.startPerformanceStatisticsCollection(
      mb.PerformanceStatisticsOptions(
        samplerOptions: [mb.PerformanceSamplerOptions.CUMULATIVE],
        samplingDurationMillis: 550,
      ),
      timings,
    );
    await map.easeTo(
      view(library, 52, 18.2, 118),
      mb.MapAnimationOptions(duration: 3500),
    );
    await frames(42);
    // ignore: experimental_member_use
    map.stopPerformanceStatisticsCollection();
    binding.reportData = {'native_rendering': timings.samples};

    for (final (id, name, bearing) in [
      (library, 'library', 37.0),
      ('uob-survey-b08', 'technology', 24.0),
      ('uob-survey-b06', 'gymnasium', 28.0),
    ]) {
      if (!before && id == library) {
        await tester.tap(find.byTooltip('Search campus'));
        await frames(3);
        await tester.enterText(find.byType(TextField), 'Main Campus Library');
        await frames(3);
        await tester.tap(find.text('Issam Fares Library Learning Center'));
      } else if (!before && id == 'uob-survey-b08') {
        await map.setCamera(view(id, 0, 17.2, 0));
        await frames(12);
        final point = adapter!.point(
          model.data!.destinations['$id-place']!.point,
        );
        final pixel = await map.pixelForCoordinate(point);
        final screen =
            tester.getTopLeft(find.byType(mb.MapWidget)) +
            Offset(pixel.x, pixel.y);
        final ratio = tester.view.devicePixelRatio;
        debugPrint(
          'CAMPUS_RENDER_TAP ${(screen.dx * ratio).round()} ${(screen.dy * ratio).round()}',
        );
      } else {
        await model.selectBuilding(id);
      }
      await frames(!before && id == library ? 22 : 10);
      if (!before) {
        expect(model.selected?.buildingId, id);
        final sections = (model.data!.buildings['features'] as List)
            .map((feature) => feature['properties'] as Map)
            .where((properties) => properties['building_id'] == id);
        for (final section in sections) {
          final state = await map.getFeatureState(
            'campus-buildings',
            null,
            section['id'] as String,
          );
          expect((jsonDecode(state) as Map)['selected'], isTrue);
        }
      }
      await capture('$name-3d', view(id, 52, 17.95, bearing));
      model.closeSelection();
      await frames(6);
    }
    if (!before) {
      await capture('search-override', view('uob-survey-b41', 0, 14.8, 0));
      await tester.tap(find.byTooltip('Search campus'));
      await frames(3);
      await tester.enterText(find.byType(TextField), 'Southeast campus-area');
      await frames(3);
      await tester.tap(find.text('Southeast campus-area structure'));
      await frames(22);
      expect(model.selected?.id, 'uob-survey-b41-place');
      expect(
        await renderedDestinations(CampusStyleData.selectedDestinationLayer),
        contains('uob-survey-b41-place'),
      );
      expect(
        await renderedDestinations(CampusStyleData.destinationsLayer),
        isNot(contains('uob-survey-b41-place')),
      );
      await capture(
        'search-override-selected',
        view('uob-survey-b41', 0, 14.8, 0),
      );
      model.closeSelection();
      await frames(6);
    }
    if (!before) {
      await tester.tap(find.byTooltip('Switch to 2D'));
      await frames(10);
      expect((await map.getCameraState()).pitch, closeTo(0, .1));
    }
    await capture('core-2d', view(library, 0, 17.9, 0));
    if (!before) {
      expect(await visible(trees), isTrue);
      expect(await map.styleLayerExists(crowns), isFalse);
      await tester.tap(find.byTooltip('Switch to 3D'));
      await frames(10);
      expect(
        (await map.getCameraState()).pitch,
        closeTo(CampusCartography.overviewPitch, .1),
      );
      await capture('far-3d', view(library, 44, 16.9, 20));
      await tester.tap(find.byTooltip('Reset north'));
      await frames(10);
      expect((await map.getCameraState()).bearing, closeTo(0, .1));
    }
    await capture('gate-3d', view('uob-main-gate', 48, 18.5, 28));
    if (!before) {
      expect(await map.styleLayerExists('campus-main-gate-model'), isTrue);
      expect(await visible('campus-main-gate-model'), isTrue);
      await capture('west-gate', view('uob-west-access-gate', 0, 18.4, 0));
      expect(
        await renderedDestinations(CampusStyleData.destinationsLayer),
        contains('uob-west-access-gate-place'),
      );
      await capture('stairs-detail', view('uob-survey-b16', 28, 19.1, 37));
    }
    await capture('infrastructure', view('uob-athletics-track', 35, 17.1, 0));
    dark.value = true;
    await frames(12);
    await capture('core-night', view(library, 52, 17.9, 37));
    if (!before) {
      final previous = installations;
      await adapter!.reload();
      for (
        var attempt = 0;
        attempt < 160 && installations == previous;
        attempt++
      ) {
        await frames(1);
      }
      expect(installations, greaterThan(previous));
      expect(await visible(trees), isTrue);
      expect(await map.styleLayerExists(crowns), isFalse);
      await capture('core-night-reload', view(library, 52, 17.9, 37));
      await tester.tap(find.byTooltip('Campus overview'));
      await frames(10);
      expect(
        (await map.getCameraState()).zoom,
        closeTo(CampusCartography.overviewZoom, .01),
      );
    }
    expect(model.mapError, isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
