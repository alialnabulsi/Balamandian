import 'package:flutter/material.dart';

import '../../core/ui/brand.dart';
import '../../core/ui/buttons/app_icon_button.dart';
import '../../core/ui/navigation/app_motion.dart';
import '../../core/ui/navigation/app_screen_header.dart';

class AiHeader extends StatelessWidget {
  const AiHeader({
    super.key,
    required this.onBack,
    required this.onHistory,
    required this.onNew,
  });

  final VoidCallback onBack, onHistory, onNew;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: kToolbarHeight,
    child: AppScreenHeader(
      primary: false,
      title: 'AI Assistant',
      titleLeading: const UniversityCrest(size: 24, decorative: true),
      onBack: onBack,
      actions: [
        AppIconButton(
          tooltip: 'Conversation history',
          onPressed: onHistory,
          icon: Icons.history_rounded,
        ),
        AppIconButton(
          tooltip: 'New chat',
          onPressed: onNew,
          icon: Icons.edit_note_rounded,
        ),
      ],
    ),
  );
}

class AiReadingControl extends StatelessWidget {
  const AiReadingControl({
    super.key,
    required this.visible,
    required this.child,
    this.alignment = Alignment.center,
  });

  final bool visible;
  final Widget child;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween<double>(end: visible ? 1 : 0),
    duration: reduceAppMotion(context)
        ? Duration.zero
        : const Duration(milliseconds: 150),
    curve: Curves.easeOut,
    child: child,
    builder: (context, factor, child) => ClipRect(
      child: Align(
        alignment: alignment,
        heightFactor: factor,
        child: factor == 0
            ? null
            : ExcludeFocus(
                excluding: !visible,
                child: ExcludeSemantics(
                  excluding: !visible,
                  child: IgnorePointer(ignoring: !visible, child: child),
                ),
              ),
      ),
    ),
  );
}

class AiThreadNotice extends StatelessWidget {
  const AiThreadNotice({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            liveRegion: true,
            child: Text(message, style: Theme.of(context).textTheme.bodySmall),
          ),
        ),
        TextButton(onPressed: onRetry, child: const Text('Retry')),
      ],
    ),
  );
}
