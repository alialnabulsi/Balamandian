import 'dart:async';
import 'dart:convert';

import 'package:balamandian/data/repositories/campus_location_repository.dart';
import 'package:balamandian/data/repositories/campus_repository.dart';
import 'package:balamandian/data/services/campus_dataset_service.dart';
import 'package:balamandian/data/services/campus_location_service.dart';
import 'package:balamandian/domain/models/campus/campus_data.dart';
import 'package:balamandian/domain/models/campus/campus_route.dart';
import 'package:balamandian/domain/models/campus/geo_point.dart';
import 'package:balamandian/domain/models/campus/navigation_fix.dart';
import 'package:balamandian/ui/core/themes/app_theme.dart';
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

import '../test/campus_test_support.dart';

class _Timings implements mb.PerformanceStatisticsListener {
  final samples = <double>[];

  @override
  void onPerformanceStatisticsCollected(mb.PerformanceStatistics statistics) {
    samples.add(statistics.mapRenderDurationStatistics.medianMillis);
  }
}

Future<CampusData> _verifiedTestGraph() async {
  // Only the isolated test uses these in-memory approvals and injected fixes.
  const root = 'assets/maps/campus/';
  final documents = <String, String>{
    for (final key in CampusDatasetService.files)
      key: await rootBundle.loadString('$root$key.geojson'),
    'campus': await rootBundle.loadString('${root}campus.json'),
    'site_features': await rootBundle.loadString(
      '${root}site_features.geojson',
    ),
  };
  for (final key in ['entrances', 'pedestrian_edges']) {
    final collection = jsonDecode(documents[key]!) as Json;
    for (final entry in collection['features'] as List) {
      final properties = entry['properties'] as Json;
      properties['source'] = 'Controlled device test, in-memory approval';
      properties['verification'] = 'field_confirmed';
    }
    documents[key] = jsonEncode(collection);
  }
  return CampusDatasetService().parse(documents);
}

Future<void> _reveal() =>
    const MethodChannel('balamandian/splash').invokeMethod<void>('reveal');

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized()
    ..shouldPropagateDevicePointerEvents = true;
  const demo = CampusMapViewModel.demoBuild;
  const testDeviceLocation = bool.fromEnvironment(
    'CAMPUS_DEVICE_PERMISSION_TEST',
  );
  final metrics = <String, Object?>{};

  if (testDeviceLocation && !demo) {
    testWidgets(
      'Android precise foreground permission and real location provider',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(home: Scaffold(body: Text('Checking location'))),
        );
        await _reveal();
        final service = ForegroundCampusLocationService();
        await tester.runAsync(() async {
          debugPrint('CAMPUS_GPS_PROMPT');
          final access = await service.access(request: true);
          metrics['android_location_access'] = access.name;
          expect(access, LocationAccess.ready);
          try {
            final reading = await service.watch().first.timeout(
              const Duration(seconds: 24),
            );
            metrics['android_location_fix_received'] = true;
            metrics['android_location_accuracy_m'] = reading.accuracy;
            expect(reading.accuracy, isNonNegative);
          } on TimeoutException {
            metrics['android_location_fix_received'] = false;
          }
        });
      },
    );
  }

  testWidgets(
    'Native unified planner and ${demo ? 'isolated demo' : 'controlled GPS navigation'}',
    (tester) async {
      expect(CampusMapConfiguration.configured, isTrue);
      CampusMapConfiguration.initialize();
      final load = Stopwatch()..start();
      final gps = FakeCampusLocationService();
      final model = CampusMapViewModel(
        repository: demo
            ? AssetCampusRepository(read: rootBundle.loadString)
            : FakeCampusRepository(await _verifiedTestGraph()),
        location: CampusLocationRepository(gps),
      );
      final dark = ValueNotifier(false);
      addTearDown(gps.dispose);
      addTearDown(model.dispose);
      addTearDown(dark.dispose);
      await model.load();
      load.stop();
      final data = model.data!;
      expect(data.fixture, isFalse);
      expect(data.liveRoutingAvailable, !demo);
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
                  onReady: (ready) {
                    adapter = ready;
                    installations++;
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await _reveal();

      Future<void> frames(int count) async {
        for (var i = 0; i < count; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)),
          );
        }
      }

      Future<void> capture(String name) async {
        await frames(4);
        debugPrint('CAMPUS_RENDER_CAPTURE $name');
        await frames(8);
      }

      for (var i = 0; i < 180 && adapter == null; i++) {
        await frames(1);
      }
      expect(adapter, isNotNull, reason: model.mapError);
      final map = adapter!.map;
      const library = 'uob-survey-b09-place';
      const gate = 'uob-main-gate-place';
      const track = 'uob-athletics-track-place';
      const play = 'Simulate walk (demo mode)';

      if (!demo) gps.state = LocationAccess.denied;
      await tester.tap(find.byTooltip('Search campus'));
      await frames(4);
      await tester.enterText(find.byType(TextField), 'Main Campus Library');
      await frames(4);
      await tester.tap(find.text('Issam Fares Library Learning Center'));
      await frames(12);
      await tester.ensureVisible(find.text('Directions'));
      await tester.tap(find.text('Directions'));
      await frames(10);
      expect(model.mode, CampusMapMode.planning);
      expect(model.startLabel, 'Your location');
      expect(gps.requests, 1);

      Future<void> pick(String field, String query, String result) async {
        await tester.tap(find.text(field));
        await frames(6);
        await tester.enterText(find.byType(TextField), query);
        await frames(4);
        await tester.tap(find.text(result).last);
        await frames(12);
      }

      final here = data.nodes['walk-zakhem-east']!.point;
      if (!demo) {
        expect(model.locationAccess, LocationAccess.denied);
        gps.state = LocationAccess.ready;
        await tester.tap(find.text('From'));
        await frames(6);
        await tester.tap(find.text('Your location').last);
        await frames(6);
        gps.controller.add(
          NavigationFix(point: here, accuracy: 85, time: DateTime.now()),
        );
        await frames(3);
        expect(model.locationAccess, LocationAccess.imprecise);
        expect(model.plannedRoute, isNull);
        gps.controller.add(
          NavigationFix(point: here, accuracy: 4, time: DateTime.now()),
        );
        await frames(12);
        expect(model.plannedRoute!.start.distanceTo(here), lessThan(2));
        await capture('normal-current-location-preview');
      }

      await pick('From', 'Main Gate', 'Main Gate');
      expect(model.startDestinationId, gate);
      expect(model.plannedRoute, isNotNull, reason: model.error);
      await capture(demo ? 'demo-building-preview' : 'normal-building-preview');
      final timings = _Timings();
      // ignore: experimental_member_use
      map.startPerformanceStatisticsCollection(
        mb.PerformanceStatisticsOptions(
          samplerOptions: [mb.PerformanceSamplerOptions.CUMULATIVE],
          samplingDurationMillis: 550,
        ),
        timings,
      );
      await model.togglePerspective();
      await frames(15);
      // ignore: experimental_member_use
      map.stopPerformanceStatisticsCollection();

      if (demo) {
        expect(find.byTooltip(play), findsOneWidget);
        expect(model.canStartLive, isFalse);
        await pick('To', 'Athletics Track', 'Athletics Track');
        expect(model.plannedRoute, isNull);
        expect(model.error, contains('No connected walking route'));
        await capture('demo-unreachable');
        model.startAtDestination(data.destinations[track]!);
        model.chooseEntrance('arrival-track-south');
        model.startAtEntrance(data.entrances['arrival-track-north']!);
        await frames(5);
        await model.calculate();
        await frames(14);
        expect(model.routeOptions, hasLength(2));
        await tester.tap(find.textContaining('Alternative 1'));
        await frames(12);
        await capture('demo-track-alternative');
        await pick('To', 'Library', 'Issam Fares Library Learning Center');
        model.startAtDestination(data.destinations['uob-survey-b16-place']!);
        model.chooseEntrance('arrival-library-east-plaza');
        await frames(12);
        expect(model.selected!.id, library);
        await tester.tap(find.byTooltip(play));
        await frames(8);
        expect(model.simulated, isTrue);
        model.simulationSpeedTo(4);
        await capture('demo-active-walk');
        await tester.tap(find.text('Pause'));
        await frames(5);
        expect(model.simulationPaused, isTrue);
        await tester.tap(find.text('Resume'));
        for (var i = 0; i < 200 && model.mode != CampusMapMode.arrived; i++) {
          await frames(1);
        }
        expect(model.mode, CampusMapMode.arrived);
        await capture('demo-arrival');
      } else {
        expect(find.byTooltip(play), findsNothing);
        await model.beginNavigation(simulate: true);
        expect(model.simulated, isFalse);
        gps.controller.add(
          NavigationFix(point: here, accuracy: 4, time: DateTime.now()),
        );
        await frames(4);
        await tester.tap(find.text('Start navigation'));
        await frames(5);
        expect(model.confirmCurrentOrigin, isTrue);
        await capture('normal-confirm-current-origin');
        await tester.tap(find.text('Route from your location'));
        await frames(10);
        expect(model.mode, CampusMapMode.navigating);
        expect(model.simulated, isFalse);
        expect(model.progress!.route.start.distanceTo(here), lessThan(2));
        expect(find.byTooltip('Recenter'), findsOneWidget);
        await capture('normal-injected-live-day');
        dark.value = true;
        await frames(10);
        final installed = installations;
        await adapter!.reload();
        for (var i = 0; i < 140 && installations == installed; i++) {
          await frames(1);
        }
        expect(installations, greaterThan(installed));
        expect(await map.styleLayerExists('campus-route-line'), isTrue);
        await capture('normal-injected-live-night-reload');
        final route = model.progress!.route;
        final time = DateTime.now();
        for (var step = 1; step <= 5; step++) {
          final metres = route.distance * step / 5;
          gps.controller.add(
            NavigationFix(
              point: sliceLine(route.points, metres, metres).first,
              accuracy: 4,
              time: time.add(Duration(seconds: 3 * step)),
            ),
          );
          await frames(2);
        }
        expect(model.mode, CampusMapMode.arrived);
        await capture('normal-injected-arrival');
      }
      await tester.tap(find.text('Done'));
      await frames(8);
      expect(model.mode, CampusMapMode.planning);
      expect(model.mapError, isNull);
      final values = <int>[];
      for (var n = 0; n < 30; n++) {
        final start = Stopwatch()..start();
        final paths = model.routing.planOptions(
          data,
          const RouteOrigin.node('walk-track-northwest'),
          data.destinations[track]!,
          entranceId: 'arrival-track-south',
        );
        expect(paths, hasLength(2));
        values.add(start.elapsedMicroseconds);
      }
      values.sort();
      binding.reportData = {
        ...metrics,
        'demo_build': demo,
        'initial_view_model_load_ms': load.elapsedMicroseconds / 1000,
        'routing_median_ms': values[values.length ~/ 2] / 1000,
        'routing_p95_ms': values[28] / 1000,
        'render_medians_ms': timings.samples,
      };
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
