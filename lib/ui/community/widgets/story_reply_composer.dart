import 'package:flutter/material.dart';

import '../../../data/repositories/messaging_repository.dart';
import '../../../domain/models/community.dart';
import '../view_models/story_reply_model.dart';
import 'community_actions.dart';

class StoryReplyComposer extends StatefulWidget {
  const StoryReplyComposer({
    super.key,
    required this.messaging,
    required this.story,
    required this.focus,
  });

  final MessagingRepository messaging;
  final CommunityEntry story;
  final FocusNode focus;

  @override
  State<StoryReplyComposer> createState() => _StoryReplyComposerState();
}

class _StoryReplyComposerState extends State<StoryReplyComposer> {
  late final _model = StoryReplyModel(widget.messaging, widget.story);
  final _text = TextEditingController();

  Future<void> _send() async {
    final draft = _text.text;
    if (await _model.send(draft) && mounted) {
      if (draft == _text.text) {
        _text.clear();
      }
      widget.focus.unfocus();
      communityFeedback(context, 'Reply sent');
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _model,
    builder: (context, _) => TextFieldTapRegion(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _text,
                  focusNode: widget.focus,
                  style: const TextStyle(color: Colors.white),
                  maxLength: 4000,
                  textInputAction: TextInputAction.send,
                  onEditingComplete: _send,
                  decoration: InputDecoration(
                    hintText: 'Reply to story',
                    hintStyle: const TextStyle(color: Colors.white70),
                    filled: true,
                    fillColor: Colors.black45,
                    counterText: '',
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: const BorderSide(color: Colors.white54),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: const BorderSide(color: Colors.white),
                    ),
                  ),
                ),
              ),
              ValueListenableBuilder(
                valueListenable: _text,
                builder: (context, value, _) => IconButton(
                  tooltip: 'Send story reply',
                  color: Colors.white,
                  disabledColor: Colors.white38,
                  onPressed: !_model.sending && value.text.trim().isNotEmpty
                      ? _send
                      : null,
                  icon: _model.sending
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.send_outlined),
                ),
              ),
            ],
          ),
          if (_model.error case final error?)
            Semantics(
              liveRegion: true,
              child: Text(error, style: const TextStyle(color: Colors.white)),
            ),
        ],
      ),
    ),
  );
}
