import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

typedef CampusHistoryEntry = ({String place, String? from, bool gps});

class CampusHistoryStore {
  const CampusHistoryStore({this._storage = const FlutterSecureStorage()});

  final FlutterSecureStorage _storage;

  String _key(String account) => 'balamandian.campus.recents.$account';

  Future<List<CampusHistoryEntry>> read(String account) async {
    final value = await _storage.read(key: _key(account));
    if (value == null) return const [];
    try {
      final decoded = jsonDecode(value);
      if (decoded is! List) return const [];
      return [
        for (final row in decoded.take(14))
          if (row case {
            'place': final String place,
            'from': final String? from,
            'gps': final bool gps,
          })
            (place: place, from: from, gps: gps),
      ];
    } on FormatException {
      return const [];
    }
  }

  Future<void> write(String account, List<CampusHistoryEntry> entries) =>
      entries.isEmpty
      ? _storage.delete(key: _key(account))
      : _storage.write(
          key: _key(account),
          value: jsonEncode([
            for (final entry in entries)
              {'place': entry.place, 'from': entry.from, 'gps': entry.gps},
          ]),
        );
}
