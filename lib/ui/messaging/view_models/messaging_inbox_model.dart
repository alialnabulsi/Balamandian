import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../domain/models/academic.dart';
import '../../../domain/models/messaging.dart';
import 'academic_model.dart';
import 'messaging_session.dart';

enum InboxSection {
  inbox('Inbox', 'Search conversations'),
  study('Study rooms', 'Search rooms, courses or departments'),
  channels('Official channels', 'Search channels or departments'),
  requests('Requests', 'Search requests by name');

  const InboxSection(this.label, this.searchHint);
  final String label, searchHint;

  String? get academicKind => switch (this) {
    study => 'study',
    channels => 'channel',
    _ => null,
  };
}

class MessagingInboxModel extends ChangeNotifier {
  MessagingInboxModel(this.session)
    : academic = AcademicModel(session.repository) {
    _version = session.snapshot?.version;
    session.addListener(_sync);
  }

  final MessagingSession session;
  final AcademicModel academic;
  InboxSection section = InboxSection.inbox;
  bool archived = false;
  String? kind, next, _version;
  String query = '';
  List<Conversation> conversations = const [];
  List<AcademicSpace> spaces = const [];
  bool loading = true, loadingMore = false, _disposed = false;
  bool _refreshPending = false;
  Object? error;
  Timer? _timer;
  int _generation = 0;

  String? get _academicKind => archived ? null : section.academicKind;
  bool get discovery => _academicKind != null && query.isNotEmpty;
  bool get privateInbox => !archived && section == InboxSection.inbox;

  void _sync() {
    final version = session.snapshot?.version;
    if (version == null || version == _version) return;
    _version = version;
    if (loading || loadingMore) {
      _refreshPending = true;
    } else {
      unawaited(load());
    }
  }

  void select(InboxSection value) {
    if (section == value && !archived) return;
    section = value;
    archived = false;
    kind = null;
    query = '';
    _reset();
  }

  void showArchive() {
    section = InboxSection.inbox;
    archived = true;
    kind = null;
    query = '';
    _reset();
  }

  void filter(String? value) {
    if (kind == value) return;
    kind = value;
    _reset();
  }

  void search(String value) {
    final trimmed = value.trim();
    if (query == trimmed) return;
    query = trimmed;
    _reset(debounce: true);
  }

  void _reset({bool debounce = false}) {
    _timer?.cancel();
    _generation++;
    conversations = const [];
    spaces = const [];
    next = null;
    error = null;
    loading = true;
    loadingMore = false;
    if (debounce) {
      notifyListeners();
      _timer = Timer(const Duration(milliseconds: 280), load);
    } else {
      unawaited(load());
    }
  }

  Future<void> load({bool more = false}) async {
    if (_disposed || more && (loading || loadingMore || next == null)) return;
    _timer?.cancel();
    _refreshPending = false;
    final generation = ++_generation;
    final search = query;
    final selectedKind = _academicKind ?? kind;
    final directoryKind = discovery ? selectedKind : null;
    final onlyPrivate = privateInbox;
    final mode = archived
        ? 'archived'
        : section == InboxSection.requests
        ? 'requests'
        : 'inbox';
    var cursor = more ? next : null;
    loading = !more;
    loadingMore = more;
    error = null;
    notifyListeners();
    try {
      if (directoryKind != null) {
        final page = await academic.findSpaces(directoryKind, cursor, search);
        if (!_current(generation)) return;
        spaces = {
          if (more)
            for (final space in spaces) space.id: space,
          for (final space in page.items) space.id: space,
        }.values.toList();
        next = page.next;
      } else {
        final matching = <Conversation>[];
        do {
          final page = await session.repository.conversations(
            mode: mode,
            cursor: cursor,
            search: search,
            kind: selectedKind,
          );
          if (!_current(generation)) return;
          matching.addAll(
            page.items.where((item) => !onlyPrivate || !item.academic),
          );
          cursor = page.next;
        } while (matching.isEmpty && cursor != null);
        conversations = {
          if (more)
            for (final item in conversations) item.id: item,
          for (final item in matching) item.id: item,
        }.values.toList();
        next = cursor;
      }
    } catch (failure) {
      if (_current(generation)) error = failure;
    } finally {
      if (_current(generation)) {
        loading = loadingMore = false;
        notifyListeners();
        if (_refreshPending) unawaited(load());
      }
    }
  }

  bool _current(int generation) => !_disposed && generation == _generation;

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    session.removeListener(_sync);
    super.dispose();
  }
}
