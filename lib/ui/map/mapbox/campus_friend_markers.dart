import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart' as mb;

import '../../../domain/models/campus/campus_data.dart';
import '../../core/ui/avatars/member_avatar.dart';
import '../view_models/campus_friends_view_model.dart';

/// Projects publicly shared campus areas in a batch and keeps photos and hit
/// targets in the Flutter layer above the native map.
class CampusFriendMarkers extends StatefulWidget {
  const CampusFriendMarkers({
    super.key,
    required this.map,
    required this.camera,
    required this.model,
    required this.data,
    required this.onTap,
  });

  final mb.MapboxMap map;
  final Listenable camera;
  final CampusFriendsViewModel model;
  final CampusData data;
  final Future<void> Function(String?) onTap;

  @override
  State<CampusFriendMarkers> createState() => _CampusFriendMarkersState();
}

class _CampusFriendMarkersState extends State<CampusFriendMarkers> {
  static const _size = 48.0;
  Timer? _frame;
  bool _projecting = false, _pending = false;
  List<({Offset point, List<CampusFriend> people})> _clusters = [];
  String? _selected;

  @override
  void initState() {
    super.initState();
    widget.camera.addListener(_schedule);
    widget.model.addListener(_schedule);
    _schedule();
  }

  void _schedule() {
    if (!mounted) return;
    if (!widget.model.showMarkers ||
        widget.model.friends.isEmpty ||
        widget.data.fixture) {
      if (_clusters.isNotEmpty) setState(() => _clusters = []);
      return;
    }
    _pending = true;
    if (!_projecting) {
      _frame ??= Timer(const Duration(milliseconds: 32), _project);
    }
  }

  Future<void> _project() async {
    _frame = null;
    _pending = false;
    _projecting = true;
    final friends = widget.model.friends;
    final now = DateTime.now();
    final byPlace = <String, List<CampusFriend>>{};
    for (final friend in friends) {
      if (friend.visibleUntil.isAfter(now) &&
          widget.data.destinations.containsKey(friend.placeId)) {
        (byPlace[friend.placeId] ??= []).add(friend);
      }
    }
    try {
      final pixels = byPlace.isEmpty
          ? <mb.ScreenCoordinate>[]
          : await widget.map.pixelsForCoordinates([
              for (final id in byPlace.keys)
                mb.Point(
                  coordinates: mb.Position(
                    widget.data.destinations[id]!.point.longitude,
                    widget.data.destinations[id]!.point.latitude,
                  ),
                ),
            ]);
      if (!mounted ||
          !identical(friends, widget.model.friends) ||
          !widget.model.showMarkers) {
        return;
      }
      final projected = <({Offset point, List<CampusFriend> people})>[];
      var index = 0;
      for (final people in byPlace.values) {
        final pixel = pixels[index++];
        if (!pixel.x.isFinite ||
            !pixel.y.isFinite ||
            pixel.x < 0 ||
            pixel.y < 0) {
          continue;
        }
        final point = Offset(pixel.x, pixel.y - 30);
        final close = projected.indexWhere(
          (cluster) => (cluster.point - point).distance < _size,
        );
        if (close == -1) {
          projected.add((point: point, people: [...people]));
        } else {
          projected[close].people.addAll(people);
        }
      }
      if (projected.isNotEmpty || _clusters.isNotEmpty) {
        setState(() => _clusters = projected);
      }
    } catch (_) {
      if (mounted && _clusters.isNotEmpty) setState(() => _clusters = []);
    } finally {
      _projecting = false;
      if (_pending) _schedule();
    }
  }

  @override
  void dispose() {
    _frame?.cancel();
    widget.camera.removeListener(_schedule);
    widget.model.removeListener(_schedule);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      for (final cluster in _clusters)
        Positioned(
          key: ValueKey(cluster.people.first.identity.id),
          left: cluster.point.dx - _size / 2,
          top: cluster.point.dy - _size / 2,
          child: CampusFriendAvatarMarker(
            model: widget.model,
            people: cluster.people,
            selected: _selected == cluster.people.first.identity.id,
            onTap: () async {
              if (_selected != null) return;
              setState(() => _selected = cluster.people.first.identity.id);
              final places = cluster.people
                  .map((person) => person.placeId)
                  .toSet();
              await widget.onTap(places.length == 1 ? places.single : null);
              if (mounted) setState(() => _selected = null);
            },
          ),
        ),
    ],
  );
}

class CampusFriendAvatarMarker extends StatelessWidget {
  const CampusFriendAvatarMarker({
    super.key,
    required this.model,
    required this.people,
    required this.selected,
    required this.onTap,
  });
  final CampusFriendsViewModel model;
  final List<CampusFriend> people;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final label = people.length == 1
        ? people.first.identity.displayName
        : '${people.length} campus friends';
    return Tooltip(
      message: label,
      child: SizedBox.square(
        dimension: 48,
        child: Material(
          elevation: 2,
          color: selected ? colors.primary : colors.surface,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Stack(
              alignment: Alignment.center,
              children: [
                MemberAvatar(
                  identity: people.first.identity,
                  loadAvatar: model.loadAvatar,
                  size: 40,
                ),
                if (people.length > 1)
                  PositionedDirectional(
                    top: 0,
                    end: 0,
                    child: Badge(
                      label: Text('${people.length}'),
                      backgroundColor: colors.primary,
                      textColor: colors.onPrimary,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
