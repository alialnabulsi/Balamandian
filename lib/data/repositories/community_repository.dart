import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../domain/models/community.dart';
import '../services/community_api_service.dart';
import '../services/own_story_view_store.dart';
import 'auth_repository.dart';

class CommunityRepository extends ChangeNotifier {
  CommunityRepository(this._api, this._auth);
  final CommunityApiService _api;
  final AuthRepository _auth;
  Completer<void> _cancel = Completer<void>();
  String? get userId => _auth.user?.id;
  int _revision = 0;
  int get revision => _revision;
  final _ownStoryViews = OwnStoryViewStore();
  final _storyViews = <(String, String), Future<void>>{};

  void invalidate() {
    _cancel.complete();
    _cancel = Completer<void>();
    _revision++;
    notifyListeners();
  }

  Future<Object?> _json(
    String path, {
    String method = 'GET',
    CommunityJson? data,
    Map<String, String>? query,
  }) => _auth.withSession(
    (token) => _api.json(
      token,
      method,
      path,
      data: data,
      query: query,
      cancel: method == 'GET' ? _cancel.future : null,
    ),
  );

  Future<CommunityJson> object(
    String path, {
    String method = 'GET',
    CommunityJson? data,
    Map<String, String>? query,
  }) async =>
      await _json(path, method: method, data: data, query: query)
          as CommunityJson;

  Future<CommunityPage<T>> page<T>(
    String path,
    T Function(CommunityJson) parse, {
    String? cursor,
    Map<String, String>? query,
  }) async => CommunityPage.fromJson(
    await object(path, query: {...?query, 'cursor': ?cursor}),
    parse,
  );

  Future<CommunityPage<CommunityEntry>> entries(
    String path, {
    String? cursor,
    Map<String, String>? query,
  }) => page(path, CommunityEntry.fromJson, cursor: cursor, query: query);
  Future<CommunityEntry> entry(String id) async {
    final accountId = userId;
    final entry = CommunityEntry.fromJson(await object('entries/$id'));
    if (accountId != null &&
        entry.isStory &&
        entry.isOwn &&
        entry.author.id == accountId &&
        !entry.seen &&
        (await _viewedOwnStoryIds(accountId)).contains(id)) {
      return entry.withInteraction(seen: true);
    }
    return entry;
  }

  Future<List<CommunityEntry>> stories({String? author}) async {
    final accountId = userId;
    // The rail may refresh as the viewer closes while its last receipt is in flight.
    await Future.wait(
      _storyViews.entries
          .where((receipt) => receipt.key.$1 == accountId)
          .map((receipt) => receipt.value.catchError((Object _) {})),
    );
    final entries = (await _json(
      author == null ? 'stories' : 'profiles/$author/stories',
    ) as List).cast<CommunityJson>().map(CommunityEntry.fromJson).toList();
    if (accountId == null ||
        !entries.any((story) => story.isOwn && !story.seen)) {
      return List.unmodifiable(entries);
    }
    final viewed = await _viewedOwnStoryIds(accountId);
    return List.unmodifiable([
      for (final story in entries)
        if (story.isOwn &&
            story.author.id == accountId &&
            !story.seen &&
            viewed.contains(story.id))
          story.withInteraction(seen: true)
        else
          story,
    ]);
  }

  Future<Set<String>> _viewedOwnStoryIds(String accountId) async {
    try {
      return await _ownStoryViews.viewedIds(accountId);
    } on Exception {
      return {};
    }
  }

  Future<void> recordStoryView(CommunityEntry story) async {
    final accountId = userId;
    final expiresAt = story.expiresAt;
    if (accountId == null ||
        expiresAt == null ||
        story.isOwn != (story.author.id == accountId)) {
      return;
    }
    final key = (accountId, story.id);
    await _storyViews.putIfAbsent(key, () {
      final receipt = story.isOwn
          ? _ownStoryViews.record(accountId, story.id, expiresAt)
          : mutate('entries/${story.id}/seen');
      return receipt.whenComplete(() => _storyViews.remove(key));
    });
  }

  Future<Uint8List> image(String id, {bool full = false}) => _auth.withSession(
    (t) => _api.image(t, id, full: full, cancel: _cancel.future),
  );
  Future<CommunityImage> upload(
    Uint8List bytes,
    String type,
    void Function(double) progress,
  ) async => CommunityImage.fromJson(
    await _auth.withSession((t) => _api.upload(t, bytes, type, progress)),
  );

  Future<void> mutate(
    String path, {
    String method = 'PUT',
    CommunityJson? data,
  }) async {
    await object(path, method: method, data: data);
  }

  Future<CommunityInbox> inbox({String? cursor, String? revision}) async =>
      CommunityInbox.fromJson(
        await object(
          revision == null ? 'notifications' : 'notifications/sync',
          query: {'cursor': ?cursor, 'revision': ?revision},
        ),
      );

  static String newId() {
    final random = Random.secure();
    final bytes = List.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;
    final hex = bytes.map((v) => v.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  @override
  void dispose() {
    _cancel.complete();
    _api.close();
    super.dispose();
  }
}
