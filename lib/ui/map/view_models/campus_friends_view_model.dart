import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/messaging_repository.dart';
import '../../../domain/models/campus/campus_data.dart';
import '../../../domain/models/campus/navigation_fix.dart';
import '../../../domain/models/community.dart';
import '../../../domain/models/profile_models.dart';

class CampusFriend {
  CampusFriend(CommunityJson json)
    : identity = PublicUserIdentity.fromJson(json['member']),
      placeId = json['placeId'] as String,
      updatedAt = DateTime.parse(json['updatedAt'] as String),
      visibleUntil = DateTime.parse(json['visibleUntil'] as String);

  final PublicUserIdentity identity;
  final String placeId;
  final DateTime updatedAt, visibleUntil;
}

class CampusSharing {
  CampusSharing(CommunityJson json)
    : id = json['id'] as String,
      audience = json['audience'] as String,
      expiresAt = DateTime.parse(json['expiresAt'] as String);

  final String id, audience;
  final DateTime expiresAt;
}

typedef CampusAudienceMember = ({PublicUserIdentity member, bool mutual});

class CampusFriendsViewModel extends ChangeNotifier {
  CampusFriendsViewModel(this.repository, {required this.loadAvatar});

  final MessagingRepository repository;
  final Future<Uint8List> Function(String) loadAvatar;
  final _pollInterval = const Duration(seconds: 10);
  String? _account;
  bool _active = false, _disposed = false;
  bool _reading = false, _publishing = false;
  bool showMarkers = false, busy = false, initialized = false;
  bool _watchingList = false;
  int _generation = 0, _mutations = 0;
  String? error;
  Timer? _timer, _expiry;
  CampusSharing? sharing;
  List<CampusFriend> friends = const [];
  String? _localPlace, _publishedPlace;
  DateTime? _publishedAt;
  DateTime? _attemptedAt;

  void bind(String? account) {
    if (_account == account) return;
    _generation++;
    _account = account;
    _timer?.cancel();
    _timer = null;
    _expiry?.cancel();
    _expiry = null;
    _reading = _publishing = showMarkers = busy = initialized = false;
    _localPlace = _publishedPlace = null;
    _publishedAt = _attemptedAt = null;
    error = null;
    sharing = null;
    friends = const [];
    _changed();
  }

  void activity({
    required CampusData? data,
    required NavigationFix? fix,
    required bool active,
  }) {
    if (_disposed || _account == null || repository.userId != _account) return;
    active = active && data != null && !data.fixture;
    final changed = active != _active;
    _active = active;
    _localPlace = active ? _approximatePlace(data, fix) : null;
    if (changed && !active) {
      friends = const [];
      initialized = false;
      _timer?.cancel();
      _timer = null;
      _expiry?.cancel();
      _expiry = null;
      _changed();
    }
    if (active && !initialized && !_reading) unawaited(refresh());
    unawaited(_publish());
  }

  String? _approximatePlace(CampusData? data, NavigationFix? fix) {
    if (data == null || data.fixture || fix == null || fix.accuracy > 25) {
      return null;
    }
    // Prefer a nearby mapped approach over building centroids or the provisional camera box.
    String? closest;
    var maximum = 45 - fix.accuracy;
    for (final entrance in data.entrances.values) {
      if (entrance.restricted) continue;
      final distance = fix.point.distanceTo(entrance.point);
      if (distance < maximum) {
        maximum = distance;
        closest = entrance.destinationId;
      }
    }
    return closest;
  }

  void markers(bool value) {
    showMarkers = value;
    if (value) unawaited(refresh());
    _schedule();
    _changed();
  }

  void watchList(bool value) {
    if (_disposed) return;
    _watchingList = value;
    if (value) unawaited(refresh());
    _schedule();
  }

  Future<void> refresh() async {
    if (_account == null || !_active || _reading) return;
    _reading = true;
    final generation = _generation, mutations = _mutations;
    _changed();
    try {
      final result = await repository.object('campus');
      if (!_current(generation) || !_active || mutations != _mutations) return;
      final now = DateTime.now();
      friends = (result['friends'] as List)
          .cast<CommunityJson>()
          .map(CampusFriend.new)
          .where((friend) => friend.visibleUntil.isAfter(now))
          .toList(growable: false);
      sharing = result['sharing'] == null
          ? null
          : CampusSharing(result['sharing'] as CommunityJson);
      error = null;
    } catch (_) {
      if (!_current(generation)) return;
      friends = const [];
      error = 'Campus Friends is unavailable. Try again when connected.';
    } finally {
      if (_current(generation)) {
        initialized = true;
        _reading = false;
        _schedule();
        _changed();
      }
    }
  }

  Future<List<CampusAudienceMember>> audience(String query) async {
    final generation = _generation;
    final result = await repository.object(
      'campus/audience',
      query: {'q': query},
    );
    if (!_current(generation)) return const [];
    return [
      for (final row in (result['members'] as List).cast<CommunityJson>())
        (
          member: PublicUserIdentity.fromJson(row['member']),
          mutual: row['mutual'] == true,
        ),
    ];
  }

  Future<bool> start(String audience, Set<String> recipients, int minutes) =>
      _changeSharing('PUT', {
        'audience': audience,
        'recipients': recipients.toList(),
        'minutes': minutes,
      });

  Future<bool> stop() => _changeSharing('DELETE', null);

  Future<bool> _changeSharing(String method, CommunityJson? data) async {
    if (_account == null || repository.userId != _account || busy) return false;
    final generation = _generation;
    _mutations++;
    busy = true;
    error = null;
    _changed();
    try {
      final result = await repository.object(
        'campus/sharing',
        method: method,
        data: data,
      );
      if (!_current(generation)) return false;
      sharing = method == 'DELETE' ? null : CampusSharing(result);
      _publishedPlace = null;
      _publishedAt = _attemptedAt = null;
      return true;
    } catch (_) {
      if (_current(generation)) {
        error =
            'Could not change sharing. Check your connection and try again.';
      }
      return false;
    } finally {
      if (_current(generation)) {
        busy = false;
        _schedule();
        _changed();
        unawaited(_publish());
      }
    }
  }

  Future<void> _publish() async {
    final lease = sharing;
    final now = DateTime.now();
    if (lease == null ||
        busy ||
        _publishing ||
        repository.userId != _account ||
        !lease.expiresAt.isAfter(now)) {
      return;
    }
    final place = _localPlace;
    if (_publishedPlace == place &&
        (place == null ||
            (_publishedAt != null &&
                now.difference(_publishedAt!) < const Duration(seconds: 30)))) {
      return;
    }
    if (place != null &&
        _publishedAt != null &&
        now.difference(_publishedAt!) < const Duration(seconds: 15)) {
      return;
    }
    if (_attemptedAt != null &&
        now.difference(_attemptedAt!) < const Duration(seconds: 8) &&
        (place != null || _publishedPlace == null)) {
      return;
    }
    _publishing = true;
    _attemptedAt = now;
    final generation = _generation;
    try {
      await repository.object(
        'campus/sharing/${lease.id}',
        method: 'PATCH',
        data: {'placeId': place},
      );
      if (!_current(generation) || sharing?.id != lease.id) return;
      _publishedPlace = place;
      _publishedAt = now;
    } catch (_) {
      if (_current(generation) && _active) {
        error = 'Your latest location could not be shared.';
        _changed();
      }
    } finally {
      if (_current(generation)) {
        _publishing = false;
        if (place != null && _localPlace == null && _publishedPlace != null) {
          unawaited(_publish());
        }
      }
    }
  }

  void _schedule() {
    _timer?.cancel();
    _scheduleExpiry();
    if (!_active ||
        _account == null ||
        (!showMarkers && !_watchingList && sharing == null)) {
      return;
    }
    _timer = Timer(_pollInterval, () {
      unawaited(refresh());
      unawaited(_publish());
    });
  }

  void _scheduleExpiry() {
    _expiry?.cancel();
    if (!_active) return;
    var deadline = sharing?.expiresAt;
    for (final friend in friends) {
      if (deadline == null || friend.visibleUntil.isBefore(deadline)) {
        deadline = friend.visibleUntil;
      }
    }
    if (deadline == null) return;
    _expiry = Timer(deadline.difference(DateTime.now()), () {
      final now = DateTime.now();
      friends = friends
          .where((friend) => friend.visibleUntil.isAfter(now))
          .toList(growable: false);
      if (sharing case final active? when !active.expiresAt.isAfter(now)) {
        sharing = null;
      }
      _changed();
      _scheduleExpiry();
    });
  }

  bool _current(int generation) =>
      !_disposed && generation == _generation && repository.userId == _account;
  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _expiry?.cancel();
    super.dispose();
  }
}
