import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Keeps self-view receipts on this device. The API records views by others.
class OwnStoryViewStore {
  OwnStoryViewStore({this._storage = const FlutterSecureStorage()});

  final FlutterSecureStorage _storage;
  Future<void> _writes = Future.value();

  String _key(String accountId) => 'balamandian.own_story_views.$accountId';

  Future<Map<String, int>> _read(String accountId) async {
    final value = await _storage.read(key: _key(accountId));
    if (value == null) return {};
    final now = DateTime.now().millisecondsSinceEpoch;
    try {
      final decoded = jsonDecode(value);
      if (decoded is Map<String, dynamic>) {
        return {
          for (final entry in decoded.entries)
            if (entry.value case final int expiresAt when expiresAt > now)
              entry.key: expiresAt,
        };
      }
    } on FormatException {
      // Discard unreadable receipts. The next successful write replaces them.
    }
    return {};
  }

  Future<Set<String>> viewedIds(String accountId) async =>
      (await _read(accountId)).keys.toSet();

  Future<void> record(String accountId, String storyId, DateTime expiresAt) {
    final write = _writes.then((_) async {
      if (!expiresAt.isAfter(DateTime.now())) return;
      final receipts = await _read(accountId);
      if (receipts.containsKey(storyId)) return;
      receipts[storyId] = expiresAt.millisecondsSinceEpoch;
      await _storage.write(key: _key(accountId), value: jsonEncode(receipts));
    });
    _writes = write.catchError((Object _) {});
    return write;
  }
}
