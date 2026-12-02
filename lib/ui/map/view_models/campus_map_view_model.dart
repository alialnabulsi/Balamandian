import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../data/repositories/campus_repository.dart';
import '../../../data/repositories/campus_location_repository.dart';
import '../../../data/services/route_simulation_service.dart';
import '../../../data/services/campus_history_store.dart';
import '../../../domain/models/campus/campus_data.dart';
import '../../../domain/models/campus/campus_route.dart';
import '../../../domain/models/campus/geo_point.dart';
import '../../../domain/models/campus/navigation_fix.dart';
import '../../../domain/services/campus_routing_service.dart';
import '../../../domain/services/destination_search.dart';
import '../../../domain/services/navigation_progress.dart';
import '../mapbox/campus_map_adapter.dart';
import 'campus_friends_view_model.dart';
import 'campus_recents.dart';

enum CampusMapMode { explore, search, selected, planning, navigating, arrived }

/// A deliberate camera request, consumed by the view after overlay layout.
class CampusCameraRequest {
  const CampusCameraRequest(this.revision, {this.point, this.route});
  final int revision;
  final GeoPoint? point;
  final CampusRoute? route;
}

class CampusSearchSnapshot {
  const CampusSearchSnapshot({
    this.places = const [],
    this.loading = false,
    this.error,
  });
  final List<CampusDestination> places;
  final bool loading;
  final String? error;
}

class CampusMapViewModel extends ChangeNotifier {
  static const demoBuild =
      !kReleaseMode && bool.fromEnvironment('MAP_DEMO_MODE');
  static const _fixAge = Duration(seconds: 20);
  CampusMapViewModel({
    required this.repository,
    required this.location,
    this.routing = const CampusRoutingService(),
    this.search = const DestinationSearch(),
    this.debugGraph = false,
    CampusHistoryStore historyStore = const CampusHistoryStore(),
    this.friends,
  }) : recents = CampusRecents(historyStore) {
    recents.addListener(_notify);
  }
  final CampusRepository repository;
  final CampusLocationRepository location;
  final CampusRoutingService routing;
  final DestinationSearch search;
  final bool debugGraph;
  final CampusRecents recents;
  final CampusFriendsViewModel? friends;
  final navigationFocus = ValueNotifier<bool>(false);
  final cameraBearing = ValueNotifier<double>(0);
  CampusData? data;
  CampusMapAdapter? _map;
  CampusMapMode mode = CampusMapMode.explore;
  bool loading = false,
      calculating = false,
      mapLoading = true,
      threeDimensional = true;
  bool follow = true, avoidStairs = false, usingGps = false, _disposed = false;
  bool preferPedestrian = true;
  bool _visible = true,
      _foreground = true,
      _wantsLocation = false,
      _dark = false;
  String? error, mapError, queryCategory, startDestinationId, entranceId;
  String query = '';
  bool get searching => mode == CampusMapMode.search;
  CampusMapMode _beforeSearch = CampusMapMode.explore;
  bool campusSheetDismissed = false;
  bool _requestingLocation = false;
  bool startingNavigation = false;
  bool confirmCurrentOrigin = false;
  int _cameraRevision = 0;
  CampusCameraRequest? cameraRequest;
  int mapRetryRevision = 0;
  ({double top, double right, double bottom, double legalBottom})? _viewport;
  bool get directionsAvailable =>
      data?.routingAvailable == true && destinationEntrances.isNotEmpty;
  bool get canSwap =>
      startDestinationId != null &&
      selected != null &&
      startDestinationId != selected!.id;
  bool get demoMode => demoBuild;
  bool get canStartLive =>
      data?.liveRoutingAvailable == true &&
      plannedRoute?.provisional == false &&
      plannedRoute!.points.length > 1;
  bool get canSimulate =>
      demoMode && plannedRoute != null && plannedRoute!.points.length > 1;
  CampusDestination? selected;
  RouteOrigin? origin;
  String startLabel = 'Choose a starting point';
  CampusRoute? plannedRoute;
  List<CampusRoute> routeOptions = const [];
  List<CampusRoute> get alternativeRoutes => [
    for (final route in routeOptions)
      if (route != plannedRoute) route,
  ];
  NavigationProgress? progress;
  NavigationFix? fix;
  LocationAccess locationAccess = LocationAccess.idle;
  StreamSubscription<NavigationFix>? _gpsSubscription, _simulationSubscription;
  RouteSimulationService? _simulation;
  Timer? _acquisition, _fixExpiry;
  Future<void>? _planning;
  GeoPoint? _lastPreviewPosition;
  DateTime? _lastRerouteAttempt;
  Future<void> _rendering = Future<void>.value();
  int _locationGeneration = 0, _routeGeneration = 0;
  bool get simulated => _simulation != null;
  bool get simulationPaused => _simulation?.paused ?? true;
  double get simulationSpeed => _simulation?.speed ?? 1;
  bool get navigating =>
      mode == CampusMapMode.navigating || mode == CampusMapMode.arrived;
  bool get focused => navigating && _visible;
  NavigationFix? get _preciseFix =>
      locationAccess == LocationAccess.ready &&
          fix != null &&
          fix!.accuracy <= 25 &&
          DateTime.now().difference(fix!.time).abs() <= _fixAge
      ? fix
      : null;

  List<CampusDestination> routePlaces(String query) =>
      search.search(data?.destinations.values ?? const [], query);

  String? placeReference(CampusDestination destination) {
    final sameName = data?.destinations.values.any(
      (place) => place.id != destination.id && place.name == destination.name,
    );
    return sameName == true && destination.code.isNotEmpty
        ? destination.code
        : null;
  }

  CampusSearchSnapshot get searchSnapshot {
    if (loading) return const CampusSearchSnapshot(loading: true);
    if (data == null) {
      return CampusSearchSnapshot(
        error: error ?? 'Places unavailable. Try again.',
      );
    }
    try {
      return CampusSearchSnapshot(
        places: search.search(
          data!.destinations.values,
          query,
          category: queryCategory,
        ),
      );
    } on Object {
      return const CampusSearchSnapshot(
        error: 'Places could not be searched. Try again.',
      );
    }
  }

  List<CampusDestination> get results => searchSnapshot.places;
  List<String> get categories =>
      (data?.destinations.values.map((d) => d.category).toSet().toList() ?? [])
        ..sort();
  List<CampusEntrance> get destinationEntrances =>
      selected?.entranceIds
          .map((id) => data!.entrances[id]!)
          .where(const WalkingPolicy().permitsEntrance)
          .toList() ??
      [];
  bool get mapAttached => _map != null;
  void retrySearch() {
    if (!searching) return;
    if (data == null) {
      unawaited(load());
    } else {
      _notify();
    }
  }

  void _notify() {
    if (_disposed) return;
    if (navigationFocus.value != focused) navigationFocus.value = focused;
    friends?.activity(
      data: data,
      fix: !simulated && locationAccess == LocationAccess.ready
          ? _preciseFix
          : null,
      active: _visible && _foreground,
    );
    notifyListeners();
  }

  void bindAccount(String? account) {
    recents.bind(account);
    friends?.bind(account);
  }

  Future<void> openPlace(
    String placeId, {
    bool directionsRequested = false,
    String? from,
    bool gps = false,
  }) async {
    await load();
    if (_disposed || data?.destinations[placeId] == null) return;
    if (mode == CampusMapMode.planning || navigating) closeSelection();
    await select(data!.destinations[placeId]!);
    if (_disposed || !directionsRequested) return;
    directions();
    if (!directionsAvailable) return;
    if (from case final id? when data!.destinations.containsKey(id)) {
      startAtDestination(data!.destinations[id]!);
    } else if (gps) {
      await locate(asOrigin: true);
    }
  }

  Future<void> load() async {
    if (loading || data != null) return;
    loading = true;
    error = null;
    _notify();
    try {
      final loaded = await repository.load();
      if (_disposed) return;
      data = loaded;
    } on Object {
      if (!_disposed) {
        error = 'Campus data could not be loaded or validated. Please retry.';
      }
    } finally {
      loading = false;
      _notify();
    }
  }

  Future<void> attach(CampusMapAdapter map, {required bool dark}) async {
    _map = map;
    _dark = dark;
    mapLoading = true;
    mapError = null;
    _notify();
    await _render(() async {
      await map.install(
        data!,
        debugGraph: kDebugMode && debugGraph,
        dark: dark,
      );
      await map.route(
        plannedRoute,
        alternatives: mode == CampusMapMode.planning
            ? alternativeRoutes
            : const [],
      );
      await map.highlight(selected?.buildingId);
      await map.selectDestination(selected?.id);
      await map.position(fix, simulated: simulated);
      if (_viewport case final insets?) {
        await map.viewport(
          top: insets.top,
          right: insets.right,
          bottom: insets.bottom,
          legalBottom: insets.legalBottom,
        );
      }
    });
    if (_disposed || _map != map) return;
    mapLoading = false;
    _notify();
  }

  void detach(CampusMapAdapter map) {
    if (_map == map) _map = null;
  }

  void viewport({
    required double top,
    required double right,
    required double bottom,
    required double legalBottom,
  }) {
    final insets = (
      top: top,
      right: right,
      bottom: bottom,
      legalBottom: legalBottom,
    );
    if (_viewport == insets) return;
    _viewport = insets;
    if (_map case final map?) {
      unawaited(
        _render(() async {
          final latest = _viewport!;
          await map.viewport(
            top: latest.top,
            right: latest.right,
            bottom: latest.bottom,
            legalBottom: latest.legalBottom,
          );
        }),
      );
    }
  }

  void mapFailed() {
    _failMap('Map imagery unavailable. Check your connection.');
  }

  void _failMap(String message) {
    if (_disposed || (mapError != null && !mapLoading)) return;
    mapLoading = false;
    mapError = message;
    _notify();
  }

  void retryMap() {
    if (mapLoading) return;
    mapError = null;
    mapLoading = true;
    mapRetryRevision++;
    _notify();
    if (_map case final map?) unawaited(_render(map.reload));
  }

  Future<void> _render(Future<void> Function() action) {
    final target = _map;
    return _rendering = _rendering.then((_) async {
      if (_disposed || target == null || target != _map) return;
      try {
        await action();
      } on Object {
        if (!_disposed && target == _map) {
          _failMap('The map could not update. Try again.');
        }
      }
    });
  }

  Future<void> theme(bool dark) async {
    if (_dark == dark) return;
    _dark = dark;
    if (_map case final map?) await _render(() => map.light(dark));
  }

  void searchFor(String value) {
    if (!searching) return;
    query = value;
    _notify();
  }

  void beginSearch() {
    if (navigating || searching) return;
    _beforeSearch = mode;
    mode = CampusMapMode.search;
    ++_routeGeneration;
    calculating = false;
    _cancelCamera();
    _notify();
  }

  void cancelSearch() {
    if (!searching) return;
    mode = _beforeSearch;
    _notify();
  }

  void category(String? value) {
    if (!searching) beginSearch();
    queryCategory = value;
    _notify();
  }

  Future<void> select(CampusDestination destination) async {
    if (mode == CampusMapMode.planning) {
      await chooseRouteDestination(destination);
      return;
    }
    if (navigating ||
        (mode == CampusMapMode.selected && selected?.id == destination.id)) {
      return;
    }
    ++_routeGeneration;
    follow = false;
    calculating = false;
    selected = destination;
    recents.record((place: destination.id, from: null, gps: false));
    entranceId = null;
    plannedRoute = null;
    routeOptions = const [];
    progress = null;
    mode = CampusMapMode.selected;
    cameraRequest = CampusCameraRequest(
      ++_cameraRevision,
      point: destination.point,
    );
    _notify();
    if (_map case final map?) {
      await _render(() async {
        await map.route(null);
        await map.highlight(destination.buildingId);
        await map.selectDestination(destination.id);
      });
    }
  }

  Future<void> selectBuilding(String id) async {
    final candidates = data!.destinations.values.where(
      (d) => d.buildingId == id,
    );
    if (candidates.isNotEmpty) await select(candidates.first);
  }

  void directions({bool requestLocation = false}) {
    if (selected == null || mode != CampusMapMode.selected) return;
    mode = CampusMapMode.planning;
    if (origin == null) {
      usingGps = true;
      startLabel = 'Your location';
    }
    _updatePreview();
    if (usingGps && requestLocation && directionsAvailable && !data!.fixture) {
      unawaited(locate());
    }
  }

  void chooseEntrance(String? id) {
    entranceId = id;
    _invalidateRoute();
    _updatePreview();
  }

  void stairs(bool value) {
    avoidStairs = value;
    _invalidateRoute();
    _updatePreview();
  }

  void pedestrianPreference(bool value) {
    preferPedestrian = value;
    _invalidateRoute();
    _updatePreview();
  }

  void chooseRoute(CampusRoute route) {
    if (mode != CampusMapMode.planning || !routeOptions.contains(route)) return;
    startingNavigation = false;
    confirmCurrentOrigin = false;
    plannedRoute = route;
    cameraRequest = CampusCameraRequest(++_cameraRevision, route: route);
    if (_map case final map?) {
      unawaited(
        _render(() => map.route(plannedRoute, alternatives: alternativeRoutes)),
      );
    }
    _notify();
  }

  void _invalidateRoute() {
    _routeGeneration++;
    calculating = false;
    startingNavigation = false;
    confirmCurrentOrigin = false;
    _planning = null;
    _lastPreviewPosition = null;
    _cancelCamera();
    plannedRoute = null;
    routeOptions = const [];
    progress = null;
    error = null;
    if (_map case final map?) unawaited(_render(() => map.route(null)));
    _notify();
  }

  void startAtEntrance(CampusEntrance entrance) {
    if (!const WalkingPolicy().permitsEntrance(entrance)) return;
    usingGps = false;
    startDestinationId = entrance.destinationId;
    origin = RouteOrigin.node(entrance.nodeId, evidence: entrance.evidence);
    startLabel = entrance.name;
    _invalidateRoute();
  }

  void startAtDestination(CampusDestination destination) {
    if (mode != CampusMapMode.planning) return;
    usingGps = false;
    startDestinationId = destination.id;
    origin = RouteOrigin.destination(destination.id);
    startLabel = destination.name;
    _invalidateRoute();
    _updatePreview();
  }

  Future<void> chooseRouteDestination(CampusDestination destination) async {
    if (mode != CampusMapMode.planning) return;
    selected = destination;
    entranceId = null;
    _invalidateRoute();
    if (_map case final map?) {
      unawaited(
        _render(() async {
          await map.selectDestination(destination.id);
          await map.highlight(destination.buildingId);
        }),
      );
    }
    _updatePreview();
  }

  void startAtMapPoint(GeoPoint point) {
    if (mode != CampusMapMode.planning) return;
    usingGps = false;
    startDestinationId = null;
    origin = RouteOrigin.point(point);
    startLabel = 'Selected path location';
    _invalidateRoute();
    _updatePreview();
  }

  void chooseMapOrigin() {
    if (mode != CampusMapMode.planning) return;
    usingGps = false;
    startDestinationId = null;
    origin = null;
    startLabel = 'Map point';
    _invalidateRoute();
  }

  void swap() {
    if (!canSwap) return;
    final old = selected!;
    final target = data!.destinations[startDestinationId]!;
    unawaited(chooseRouteDestination(target));
    startAtDestination(old);
  }

  void _updatePreview() {
    if (mode != CampusMapMode.planning) return;
    if (!directionsAvailable) {
      error = 'Walking route unavailable. This place has no mapped walking approach.';
    } else if (startDestinationId == selected?.id) {
      error = 'Choose a different destination.';
    } else if (usingGps ? _preciseFix != null : origin != null) {
      unawaited(calculate());
      return;
    }
    _notify();
  }

  Future<void> calculate() {
    if (calculating && _planning != null) return _planning!;
    return _planning = _calculate();
  }

  Future<void> _calculate() async {
    if (selected == null ||
        calculating ||
        mode != CampusMapMode.planning ||
        !directionsAvailable) {
      return;
    }
    final generation = ++_routeGeneration;
    calculating = true;
    error = null;
    _notify();
    // Yield one event-loop turn so the actual computation has visible feedback.
    await Future<void>.delayed(Duration.zero);
    if (_disposed || generation != _routeGeneration) {
      return;
    }
    try {
      final gps = _preciseFix;
      if (usingGps) _lastPreviewPosition = gps?.point;
      final start = usingGps
          ? (gps == null
                ? null
                : RouteOrigin.point(gps.point, accuracy: gps.accuracy))
          : origin;
      if (start == null) {
        throw const CampusRoutingException(
          'Choose a starting point or use your current location.',
        );
      }
      final options = _previewOptions(start);
      final route = options.first;
      routeOptions = options;
      plannedRoute = route;
      if (startDestinationId != null || usingGps) {
        recents.record((
          place: selected!.id,
          from: startDestinationId,
          gps: usingGps,
        ));
      }
      cameraRequest = CampusCameraRequest(++_cameraRevision, route: route);
      if (_map case final map?) {
        await _render(() async {
          if (generation != _routeGeneration ||
              mode != CampusMapMode.planning) {
            return;
          }
          await map.route(route, alternatives: alternativeRoutes);
        });
      }
    } on CampusRoutingException catch (e) {
      plannedRoute = null;
      routeOptions = const [];
      error = e.message;
      if (_map case final map?) await _render(() => map.route(null));
    } finally {
      if (generation == _routeGeneration) {
        calculating = false;
        _notify();
      }
    }
  }

  WalkingPolicy _walkingPolicy({required bool allowProvisional}) =>
      WalkingPolicy(
        avoidStairs: avoidStairs,
        preferPedestrian: preferPedestrian,
        allowProvisional: allowProvisional,
      );

  List<CampusRoute> _previewOptions(RouteOrigin start) {
    if (data!.liveRoutingAvailable) {
      try {
        return routing.planOptions(
          data!,
          start,
          selected!,
          entranceId: entranceId,
          policy: _walkingPolicy(allowProvisional: false),
        );
      } on CampusRoutingException {
        // A source-supported preview may still be available.
      }
    }
    return routing.planOptions(
      data!,
      start,
      selected!,
      entranceId: entranceId,
      policy: _walkingPolicy(allowProvisional: true),
    );
  }

  Future<void> locate({bool asOrigin = false, bool request = true}) async {
    if (_disposed || simulated || !_visible || !_foreground) {
      return;
    }
    if (asOrigin) {
      usingGps = true;
      startDestinationId = null;
      origin = null;
      startLabel = 'Your location';
      _invalidateRoute();
      if (_preciseFix != null) {
        _updatePreview();
        return;
      }
    }
    if (_requestingLocation || locationAccess == LocationAccess.acquiring) {
      return;
    }
    _requestingLocation = true;
    _wantsLocation = true;
    final generation = ++_locationGeneration;
    _acquisition?.cancel();
    _fixExpiry?.cancel();
    locationAccess = LocationAccess.acquiring;
    _notify();
    try {
      final previous = _gpsSubscription;
      _gpsSubscription = null;
      await previous?.cancel();
      if (_disposed || generation != _locationGeneration) return;
      final access = await location.access(request: request);
      if (_disposed ||
          generation != _locationGeneration ||
          !_visible ||
          !_foreground) {
        return;
      }
      locationAccess = access;
      if (access == LocationAccess.ready) {
        locationAccess = LocationAccess.acquiring;
        void unavailable() {
          if (_disposed || generation != _locationGeneration) return;
          _acquisition?.cancel();
          _fixExpiry?.cancel();
          locationAccess = LocationAccess.unavailable;
          startingNavigation = false;
          unawaited(_gpsSubscription?.cancel());
          _gpsSubscription = null;
          _notify();
        }

        _gpsSubscription = location.fixes.listen(
          (value) {
            if (generation == _locationGeneration) _onGps(value);
          },
          onError: (Object _) => unavailable(),
          onDone: unavailable,
        );
      }
      if (locationAccess == LocationAccess.acquiring) {
        _acquisition = Timer(const Duration(seconds: 25), () {
          if (_disposed ||
              generation != _locationGeneration ||
              (locationAccess != LocationAccess.acquiring &&
                  locationAccess != LocationAccess.imprecise)) {
            return;
          }
          locationAccess = LocationAccess.unavailable;
          startingNavigation = false;
          unawaited(_gpsSubscription?.cancel());
          _gpsSubscription = null;
          _notify();
        });
      }
    } on Object {
      if (!_disposed && generation == _locationGeneration) {
        locationAccess = LocationAccess.unavailable;
      }
    } finally {
      _requestingLocation = false;
      if (!_disposed &&
          generation != _locationGeneration &&
          _wantsLocation &&
          _visible &&
          _foreground &&
          !simulated) {
        unawaited(locate(request: false));
      }
    }
    if (locationAccess != LocationAccess.acquiring &&
        locationAccess != LocationAccess.ready &&
        locationAccess != LocationAccess.imprecise) {
      startingNavigation = false;
    }
    _notify();
  }

  void _onGps(NavigationFix value) {
    if (_disposed || simulated || !_visible || !_foreground) return;
    if (DateTime.now().difference(value.time).abs() > _fixAge) {
      return;
    }
    if (!value.accuracy.isFinite ||
        value.accuracy < 0 ||
        !value.point.longitude.isFinite ||
        !value.point.latitude.isFinite ||
        value.point.longitude.abs() > 180 ||
        value.point.latitude.abs() > 90 ||
        (fix != null && !value.time.isAfter(fix!.time))) {
      return;
    }
    fix = value;
    final precise = value.accuracy <= 25;
    locationAccess = precise ? LocationAccess.ready : LocationAccess.imprecise;
    if (precise) {
      _acquisition?.cancel();
      _fixExpiry?.cancel();
      final remaining = _fixAge - DateTime.now().difference(value.time);
      _fixExpiry = Timer(remaining, () {
        if (!_disposed && !simulated && identical(fix, value)) {
          locationAccess = LocationAccess.stale;
          _notify();
        }
      });
      if (mode == CampusMapMode.navigating) _advance(value);
      if (mode == CampusMapMode.planning) {
        if (startingNavigation) {
          _startFromFix(value);
        } else if (!confirmCurrentOrigin &&
            usingGps &&
            (_lastPreviewPosition?.distanceTo(value.point) ??
                    double.infinity) >=
                6) {
          _updatePreview();
        }
      }
    }
    if (_map case final map?) {
      unawaited(
        _render(() async {
          await map.position(value, simulated: false);
          if (follow && precise) {
            await map.focus(
              value.point,
              heading: value.heading,
              navigation: navigating,
            );
          }
        }),
      );
    }
    _notify();
  }

  Future<void> locationSettings() async {
    try {
      await location.settings(locationAccess);
    } on Object {
      error = 'Settings could not be opened. Open location permissions in Android settings.';
      _notify();
    }
  }

  Future<void> beginNavigation({bool simulate = false}) async {
    if (mode != CampusMapMode.planning || calculating) return;
    final route = plannedRoute;
    if (route == null || route.points.length < 2) {
      error = 'Choose a walking route with some distance to navigate.';
      _notify();
      return;
    }
    if (!simulate) {
      if (!canStartLive) {
        error = data!.fixture
            ? 'Live navigation is unavailable on the demo map.'
            : 'Live guidance requires a field-verified walking route.';
        _notify();
        return;
      }
      startingNavigation = true;
      confirmCurrentOrigin = false;
      error = null;
      _notify();
      if (_preciseFix case final gps?) {
        _startFromFix(gps);
      } else {
        await locate();
      }
      return;
    }
    if (!canSimulate) return;
    ++_locationGeneration;
    _acquisition?.cancel();
    _fixExpiry?.cancel();
    unawaited(_gpsSubscription?.cancel());
    _gpsSubscription = null;
    locationAccess = LocationAccess.idle;
    error = null;
    progress = NavigationProgress(route);
    _lastRerouteAttempt = null;
    follow = true;
    mode = CampusMapMode.navigating;
    if (_map case final map?) {
      unawaited(_render(() => map.route(route)));
    }
    _simulation = RouteSimulationService(route);
    _simulationSubscription = _simulation!.fixes.listen((value) {
      if (_disposed) return;
      fix = value;
      _advance(value);
      if (_map case final map?) {
        unawaited(
          _render(() async {
            await map.position(value, simulated: true);
            if (follow) {
              await map.focus(
                value.point,
                heading: value.heading,
                navigation: true,
              );
            }
          }),
        );
      }
      _notify();
    });
    _simulation!.advance(Duration.zero);
    if (_visible && _foreground) _simulation!.resume();
    _notify();
  }

  void _startFromFix(NavigationFix gps, {bool useCurrentOrigin = false}) {
    startingNavigation = false;
    final preview = plannedRoute;
    if (mode != CampusMapMode.planning || preview == null || !canStartLive) {
      return;
    }
    if (!usingGps &&
        !useCurrentOrigin &&
        gps.point.distanceTo(preview.start) > math.max(18.0, gps.accuracy)) {
      confirmCurrentOrigin = true;
      _notify();
      return;
    }
    confirmCurrentOrigin = false;
    try {
      final route = routing.plan(
        data!,
        RouteOrigin.point(gps.point, accuracy: gps.accuracy),
        selected!,
        entranceId: entranceId,
        policy: _walkingPolicy(allowProvisional: false),
      );
      if (route.points.length < 2 || route.distance < 1) {
        error = 'You are already at the destination approach.';
        _notify();
        return;
      }
      plannedRoute = route;
      routeOptions = [route];
      usingGps = true;
      startDestinationId = null;
      startLabel = 'Your location';
      origin = null;
      error = null;
      progress = NavigationProgress(route);
      progress!.update(gps);
      _lastRerouteAttempt = null;
      follow = true;
      _cancelCamera();
      mode = progress!.arrived
          ? CampusMapMode.arrived
          : CampusMapMode.navigating;
      if (_map case final map?) {
        unawaited(
          _render(() async {
            await map.route(route);
            await map.position(gps, simulated: false);
            await map.focus(gps.point, heading: gps.heading, navigation: true);
          }),
        );
      }
    } on CampusRoutingException catch (e) {
      error = e.message;
    }
    _notify();
  }

  Future<void> useCurrentLocationForNavigation() async {
    if (!confirmCurrentOrigin) return;
    if (_preciseFix case final gps?) {
      _startFromFix(gps, useCurrentOrigin: true);
    } else {
      // A fresh fix will ask again if the distance from the chosen start changed.
      await beginNavigation();
    }
  }

  void _advance(NavigationFix value) {
    final reroute = progress?.update(value) ?? false;
    if (progress?.arrived == true) {
      mode = CampusMapMode.arrived;
      _simulation?.pause();
    }
    if (reroute &&
        !simulated &&
        !calculating &&
        (_lastRerouteAttempt == null ||
            value.time.difference(_lastRerouteAttempt!).inSeconds >= 15)) {
      _lastRerouteAttempt = value.time;
      unawaited(_reroute(value));
    }
  }

  Future<void> _reroute(NavigationFix value) async {
    calculating = true;
    _notify();
    try {
      final route = routing.plan(
        data!,
        RouteOrigin.point(value.point, accuracy: value.accuracy),
        selected!,
        entranceId: entranceId,
        policy: WalkingPolicy(
          avoidStairs: avoidStairs,
          preferPedestrian: preferPedestrian,
          allowProvisional: false,
        ),
      );
      plannedRoute = route;
      routeOptions = [route];
      progress = NavigationProgress(route);
      error = null;
      if (_map case final map?) await _render(() => map.route(route));
    } on CampusRoutingException catch (e) {
      error = e.message;
    } finally {
      calculating = false;
      _notify();
    }
  }

  void pauseSimulation() {
    if (simulationPaused) {
      _simulation?.resume();
    } else {
      _simulation?.pause();
    }
    _notify();
  }

  void simulationSpeedTo(double value) {
    _simulation?.speed = value;
    _notify();
  }

  void stopFollowing() {
    _cancelCamera();
    if (!follow) return;
    follow = false;
    _notify();
  }

  void cameraChanged(double bearing) {
    if (_disposed || (bearing - cameraBearing.value).abs() < 1) return;
    cameraBearing.value = bearing;
  }

  /// Clear in-memory location/route state when the authenticated account leaves.
  void resetSession() {
    _lastRerouteAttempt = null;
    _wantsLocation = false;
    ++_locationGeneration;
    _acquisition?.cancel();
    _fixExpiry?.cancel();
    unawaited(_gpsSubscription?.cancel());
    _gpsSubscription = null;
    _simulation?.dispose();
    _simulation = null;
    unawaited(_simulationSubscription?.cancel());
    _simulationSubscription = null;
    fix = null;
    selected = null;
    origin = null;
    usingGps = false;
    follow = true;
    startDestinationId = null;
    entranceId = null;
    startLabel = 'Choose a starting point';
    locationAccess = LocationAccess.idle;
    mode = CampusMapMode.explore;
    query = '';
    queryCategory = null;
    campusSheetDismissed = false;
    _invalidateRoute();
    if (_map case final map?) {
      unawaited(
        _render(() async {
          await map.position(null, simulated: false);
          await map.highlight(null);
          await map.selectDestination(null);
        }),
      );
    }
  }

  Future<void> recenter() async {
    follow = true;
    final current = simulated ? fix : _preciseFix;
    if (current == null) {
      await locate();
      return;
    }
    if (_map case final map?) {
      await _render(
        () => map.focus(
          current.point,
          heading: current.heading,
          navigation: navigating,
        ),
      );
    }
    _notify();
  }

  void endNavigation() {
    final wasSimulated = simulated;
    _simulation?.dispose();
    _simulation = null;
    unawaited(_simulationSubscription?.cancel());
    _simulationSubscription = null;
    progress = null;
    if (wasSimulated) fix = null;
    _lastRerouteAttempt = null;
    mode = CampusMapMode.planning;
    error = null;
    if (_map case final map?) {
      unawaited(
        _render(() async {
          await map.position(fix, simulated: false);
          await map.route(plannedRoute, alternatives: alternativeRoutes);
        }),
      );
    }
    if (wasSimulated && _wantsLocation && _visible && _foreground) {
      unawaited(locate(request: false));
    }
    _notify();
  }

  void closeSelection() {
    if (navigating) endNavigation();
    selected = null;
    mode = CampusMapMode.explore;
    error = null;
    _invalidateRoute();
    if (_map case final map?) {
      unawaited(
        _render(() async {
          await map.highlight(null);
          await map.selectDestination(null);
        }),
      );
    }
  }

  void dismissCampus() {
    campusSheetDismissed = true;
    _notify();
  }

  void closePlanning() {
    if (mode != CampusMapMode.planning) return;
    mode = CampusMapMode.selected;
    _invalidateRoute();
  }

  void closeContext() {
    switch (mode) {
      case CampusMapMode.search:
        cancelSearch();
      case CampusMapMode.planning:
        closePlanning();
      case CampusMapMode.selected:
        closeSelection();
      case CampusMapMode.navigating || CampusMapMode.arrived:
        endNavigation();
      case CampusMapMode.explore:
        dismissCampus();
    }
  }

  void _cancelCamera() {
    ++_cameraRevision;
    cameraRequest = null;
  }

  Future<void> frameCamera(int revision) async {
    final request = cameraRequest;
    final map = _map;
    if (request == null || request.revision != revision || map == null) return;
    cameraRequest = null;
    await _render(() async {
      if (_cameraRevision != revision || !_visible) return;
      if (request.route case final route?) {
        await map.fit(route, alternatives: alternativeRoutes);
      } else if (request.point case final point?) {
        await map.focus(point);
      }
    });
  }

  Future<void> overview() async {
    _cancelCamera();
    follow = false;
    if (_map case final map?) await _render(map.overview);
  }

  Future<void> north() async {
    if (_map case final map?) await _render(map.north);
  }

  Future<void> togglePerspective() async {
    threeDimensional = !threeDimensional;
    _notify();
    if (_map case final map?) {
      await _render(() => map.perspective(threeDimensional));
    }
  }

  void visibility(bool visible) {
    if (_disposed) return;
    if (_visible == visible) return;
    _visible = visible;
    _syncActivity();
  }

  void foreground(bool active) {
    if (_foreground == active) return;
    _foreground = active;
    _syncActivity();
  }

  void _syncActivity() {
    if (!_visible || !_foreground) {
      _cancelCamera();
      _acquisition?.cancel();
      ++_locationGeneration;
      if (locationAccess == LocationAccess.acquiring) {
        locationAccess = LocationAccess.idle;
      }
      unawaited(_gpsSubscription?.cancel());
      _gpsSubscription = null;
      _simulation?.pause();
    } else if (_wantsLocation && !simulated) {
      unawaited(locate(request: false));
    }
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    _acquisition?.cancel();
    _fixExpiry?.cancel();
    ++_locationGeneration;
    ++_routeGeneration;
    _map = null;
    unawaited(_gpsSubscription?.cancel());
    unawaited(_simulationSubscription?.cancel());
    _simulation?.dispose();
    navigationFocus.dispose();
    cameraBearing.dispose();
    recents.dispose();
    friends?.dispose();
    super.dispose();
  }
}
