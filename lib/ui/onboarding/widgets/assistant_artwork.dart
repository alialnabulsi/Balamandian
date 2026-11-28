import 'package:flutter/material.dart';

import 'animated_tool_cards.dart';
import 'assistant_preview.dart';

class AssistantArtwork extends StatelessWidget {
  const AssistantArtwork({super.key, this.compact = false, this.tiny = false});

  final bool compact, tiny;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AssistantPreview(compact: compact),
        SizedBox(height: compact ? 12 : 16),
        AnimatedToolCards(
          width: constraints.maxWidth,
          compact: true,
          tiny: tiny,
        ),
      ],
    ),
  );
}
