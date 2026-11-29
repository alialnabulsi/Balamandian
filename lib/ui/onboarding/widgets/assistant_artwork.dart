import 'package:flutter/material.dart';

import 'animated_tool_cards.dart';
import 'assistant_preview.dart';

class AssistantArtwork extends StatelessWidget {
  const AssistantArtwork({super.key, this.compact = false, this.tiny = false});

  final bool compact, tiny;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: compact ? 10 : 12,
    children: [
      AssistantPreview(compact: compact),
      AnimatedToolCards(compact: compact, tiny: tiny),
    ],
  );
}
