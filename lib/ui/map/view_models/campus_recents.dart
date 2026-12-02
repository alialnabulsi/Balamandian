import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/services/campus_history_store.dart';

class CampusRecents extends ChangeNotifier {
  CampusRecents(this.store);
  final CampusHistoryStore store;
  String? _account;
  int _generation = 0;
  bool _disposed = false;
  Future<void> _persistence = Future.value();
  List<CampusHistoryEntry> entries = const [];

  void bind(String? account) {
    if (_account == account) return;
    _account = account;
    final generation = ++_generation;
    entries = const [];
    notifyListeners();
    if (account == null) return;
    _queue(() async {
      final saved = await store.read(account);
      if (!_disposed && generation == _generation) {
        entries = List.unmodifiable(saved.toSet());
        notifyListeners();
      }
    });
  }

  void record(CampusHistoryEntry entry) => _update(
    (items) =>
        [entry, ...items.where((item) => item != entry)].take(14).toList(),
  );
  void remove(CampusHistoryEntry entry) =>
      _update((items) => items.where((item) => item != entry).toList());
  void clear() => _update((_) => []);

  void _update(
    List<CampusHistoryEntry> Function(List<CampusHistoryEntry>) change,
  ) {
    final account = _account;
    if (account == null) return;
    final generation = _generation;
    _queue(() async {
      // Read the latest persisted state if the account changed while queued.
      final current = generation == _generation
          ? entries
          : await store.read(account);
      final next = List<CampusHistoryEntry>.unmodifiable(change(current));
      if (!_disposed && generation == _generation) {
        entries = next;
        notifyListeners();
      }
      await store.write(account, next);
    });
  }

  void _queue(Future<void> Function() operation) {
    _persistence = _persistence
        .then((_) => operation())
        .catchError((Object _) {});
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
