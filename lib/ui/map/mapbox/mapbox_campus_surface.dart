import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart' as mb;

import '../../../domain/models/campus/geo_point.dart';
import '../view_models/campus_map_view_model.dart';
import 'campus_cartography.dart';
import 'campus_friend_markers.dart';
import 'campus_style_data.dart';
import 'mapbox_campus_adapter.dart';
import '../widgets/campus_friends_sheet.dart';

class MapboxCampusSurface extends StatefulWidget {
  const MapboxCampusSurface({
    super.key,
    required this.model,
    required this.topPadding,
    required this.bottomPadding,
    this.onReady,
  });
  final CampusMapViewModel model;
  final double topPadding, bottomPadding;
  final ValueChanged<MapboxCampusAdapter>? onReady;
  @override
  State<MapboxCampusSurface> createState() => _MapboxCampusSurfaceState();
}

class _MapboxCampusSurfaceState extends State<MapboxCampusSurface> {
  MapboxCampusAdapter? _adapter;
  final _friendMap = ValueNotifier<mb.MapboxMap?>(null);
  final _friendCamera = ValueNotifier<int>(0);
  StreamSubscription<mb.MapContentGestureContext>? _pan;
  int _retry = 0;
  bool _reduced = false;
  bool _selectionInstalled = false;
  int _retryRevision = 0;
  late final _initialViewport = mb.CameraViewportState(
    center: mb.Point(
      coordinates: mb.Position(
        widget.model.data!.center.longitude,
        widget.model.data!.center.latitude,
      ),
    ),
    zoom: CampusCartography.overviewZoom,
    pitch: CampusCartography.overviewPitch,
  );
  bool get _dark => Theme.of(context).brightness == Brightness.dark;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    unawaited(widget.model.theme(_dark));
  }

  @override
  void didUpdateWidget(covariant MapboxCampusSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_retryRevision != widget.model.mapRetryRevision) {
      _retryRevision = widget.model.mapRetryRevision;
      if (_adapter == null) {
        _retry++;
      } else if (!widget.model.mapAttached) {
        unawaited(_safe(_adapter!.reload));
      }
    }
  }

  Future<void> _safe(Future<void> Function() action) async {
    try {
      await action();
    } on Object {
      if (mounted) widget.model.mapFailed();
    }
  }

  void _created(mb.MapboxMap map) {
    final adapter = MapboxCampusAdapter(map, reducedMotion: () => _reduced)
      ..topPadding = widget.topPadding
      ..bottomPadding = widget.bottomPadding;
    _adapter = adapter;
    _selectionInstalled = false;
    unawaited(_pan?.cancel());
    _pan = map.gestures.pan.gestureEvents.listen(
      (_) => widget.model.stopFollowing(),
    );
    map.addInteraction(
      mb.LongTapInteraction.onMap((context) {
        final p = context.point.coordinates;
        widget.model.startAtMapPoint(
          GeoPoint(p.lng.toDouble(), p.lat.toDouble()),
        );
      }),
      interactionID: 'campus-manual-start',
    );
  }

  Future<void> _styleLoaded() async {
    if (_adapter case final adapter?) {
      await widget.model.attach(adapter, dark: _dark);
      if (mounted &&
          identical(_adapter, adapter) &&
          widget.model.mapError == null) {
        _selectionInteractions(adapter);
        if (widget.model.friends != null) _friendMap.value = adapter.map;
        widget.onReady?.call(adapter);
      }
    }
  }

  void _selectionInteractions(MapboxCampusAdapter adapter) {
    final map = adapter.map;
    // Custom layers must exist before their interactions are registered.
    for (final id in [
      CampusStyleData.destinationsLayer,
      CampusStyleData.selectedDestinationLayer,
      'campus-buildings',
    ]) {
      if (_selectionInstalled) map.removeInteraction('$id-tap');
      map.addInteraction(
        mb.TapInteraction(mb.FeaturesetDescriptor(layerId: id), (
          feature,
          context,
        ) {
          if (id.startsWith('campus-destination')) {
            final destination =
                widget.model.data?.destinations[feature.properties['id']];
            if (destination != null) {
              unawaited(widget.model.select(destination));
            }
          } else {
            final building = feature.properties['building_id'];
            if (building is String) {
              unawaited(widget.model.selectBuilding(building));
            }
          }
        }, radius: id == 'campus-buildings' ? null : 24),
        interactionID: '$id-tap',
      );
    }
    const native = 'campus-native-building-tap';
    if (_selectionInstalled) map.removeInteraction(native);
    map.addInteraction(
      mb.TapInteraction(mb.StandardBuildings(), (feature, _) {
        unawaited(
          _safe(() async {
            final id = await adapter.nativeBuilding(feature);
            if (mounted && id != null) await widget.model.selectBuilding(id);
          }),
        );
      }, stopPropagation: false),
      interactionID: native,
    );
    _selectionInstalled = true;
  }

  @override
  void dispose() {
    unawaited(_pan?.cancel());
    _friendMap.dispose();
    _friendCamera.dispose();
    if (_adapter case final adapter?) widget.model.detach(adapter);
    // MapWidget owns disposal of the native MapboxMap and its interactions.
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      _nativeMap(),
      if (widget.model.friends case final friends?)
        ValueListenableBuilder<mb.MapboxMap?>(
          valueListenable: _friendMap,
          builder: (context, map, _) => map == null
              ? const SizedBox.shrink()
              : CampusFriendMarkers(
                  map: map,
                  camera: _friendCamera,
                  model: friends,
                  data: widget.model.data!,
                  onTap: (place) => CampusFriendsSheet.show(
                    context,
                    widget.model,
                    placeId: place,
                  ),
                ),
        ),
    ],
  );

  Widget _nativeMap() => mb.MapWidget(
    key: ValueKey('campus-map-$_retry'),
    viewport: _initialViewport,
    styleUri: mb.MapboxStyles.STANDARD,
    onMapCreated: _created,
    onStyleLoadedListener: (_) => _styleLoaded(),
    onMapLoadedListener: (_) {
      _adapter?.selectionCameraChanged();
    },
    onMapIdleListener: (_) {
      if (mounted && _friendMap.value != null) _friendCamera.value++;
      if (_adapter case final adapter?) {
        unawaited(_safe(adapter.refreshBuildingSelection));
      }
    },
    onCameraChangeListener: (event) {
      if (mounted && _friendMap.value != null) _friendCamera.value++;
      if (_adapter case final adapter?) {
        adapter.selectionCameraChanged();
        unawaited(
          _safe(() => adapter.environmentCameraChanged(event.cameraState)),
        );
      }
      widget.model.cameraChanged(event.cameraState.bearing);
    },
    onMapLoadErrorListener: (event) {
      if (event.type == mb.MapLoadErrorType.STYLE ||
          event.type == mb.MapLoadErrorType.SOURCE) {
        widget.model.mapFailed();
      }
    },
  );
}
