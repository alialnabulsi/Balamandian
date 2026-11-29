import 'package:flutter/material.dart';

import '../../core/themes/startup_tokens.dart';
import 'tool_tile.dart';

class AnimatedToolCards extends StatefulWidget {
  const AnimatedToolCards({super.key, this.compact = false, this.tiny = false});
  final bool compact, tiny;

  @override
  State<AnimatedToolCards> createState() => _AnimatedToolCardsState();
}

class _AnimatedToolCardsState extends State<AnimatedToolCards>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: StartupTokens.toolCycleDuration,
  );
  bool _visible = true, _reduced = false, _foreground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.valuesOf(context).enabled;
    _reduced =
        MediaQuery.disableAnimationsOf(context) ||
        WidgetsBinding
            .instance
            .platformDispatcher
            .accessibilityFeatures
            .reduceMotion;
    _syncMotion();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncMotion();
  }

  void _syncMotion() {
    if (_visible && _foreground && !_reduced) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = StartupPalette.of(context);
    final tools = [
      (
        label: 'Schedule',
        icon: 'calendar-dots',
        foreground: scheme.primary,
        background: scheme.primaryContainer,
      ),
      (
        label: 'Notes',
        icon: 'note-pencil',
        foreground: palette.warning,
        background: palette.warningBg,
      ),
      (
        label: 'GPA',
        icon: 'calculator',
        foreground: palette.success,
        background: palette.successBg,
      ),
    ];

    return Semantics(
      label: 'Schedule, Notes, GPA',
      excludeSemantics: true,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final phase = (_reduced ? 0.0 : _controller.value) * tools.length;
            final step = phase.floor();
            final fraction = ((phase - step - .65) / .35).clamp(0.0, 1.0);
            final move = Curves.easeInOutCubic.transform(fraction);
            final offset = step + (move < .5 ? 0 : 1);
            // Keep every card within the row throughout the rotation.
            final opacity = (1 - 2 * move).abs();

            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: widget.compact ? 8 : 10,
                children: List.generate(tools.length, (slot) {
                  final tool = tools[(slot - offset) % tools.length];
                  return Expanded(
                    child: ToolTile(
                      icon: tool.icon,
                      label: tool.label,
                      foreground: tool.foreground,
                      background: tool.background,
                      compact: widget.compact,
                      tiny: widget.tiny,
                      contentOpacity: opacity,
                    ),
                  );
                }),
              ),
            );
          },
        ),
      ),
    );
  }
}
