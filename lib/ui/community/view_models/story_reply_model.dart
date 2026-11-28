import 'package:flutter/foundation.dart';

import '../../../data/repositories/community_repository.dart';
import '../../../data/repositories/messaging_repository.dart';
import '../../../domain/models/community.dart';

class StoryReplyModel extends ChangeNotifier {
  StoryReplyModel(this.messaging, this.story);

  final MessagingRepository messaging;
  final CommunityEntry story;

  bool sending = false;
  String? error;
  String? _conversation, _draft, _id;
  bool _disposed = false;

  Future<bool> send(String input) async {
    final text = input.trim();
    if (sending || text.isEmpty) return false;
    if (_draft != text) _id = null;
    _draft = text;
    final id = _id ??= CommunityRepository.newId();
    sending = true;
    error = null;
    _publish();
    try {
      final conversation = _conversation ??= await messaging.direct(
        story.author.id,
      );
      await messaging.object(
        'conversations/$conversation/messages/$id',
        method: 'PUT',
        data: {'text': text, 'referenceId': story.id, 'referenceKind': 'story'},
      );
      _id = _draft = null;
      return true;
    } catch (failure) {
      error = failure is CommunityFailure
          ? failure.message
          : 'Could not send your reply. Try again.';
      return false;
    } finally {
      sending = false;
      _publish();
    }
  }

  void _publish() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
