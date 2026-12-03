import 'package:flutter/material.dart';

import '../../core/themes/app_tokens.dart';
import 'tool_shortcut.dart';

/// Three columns at normal phone widths; fewer as available label space shrinks.
class ShortcutGrid extends StatelessWidget {
  const ShortcutGrid({super.key, required this.children, this.compact = false});
  final List<ToolShortcut> children;
  final bool compact;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scaler = MediaQuery.textScalerOf(context);
      final style = Theme.of(context).textTheme.labelLarge!;
      final scale = scaler.scale(style.fontSize!) / style.fontSize!;
      final columns =
          ((constraints.maxWidth + AppTokens.space) /
                  ((compact ? 84 : 92) * scale + AppTokens.space))
              .floor()
              .clamp(1, 3);
      final width =
          (constraints.maxWidth - AppTokens.space * (columns - 1)) / columns;
      final painter = TextPainter(
        textDirection: Directionality.of(context),
        textScaler: scaler,
      );
      double labelHeight = 0;
      final labelWidth = (width - 24).clamp(1.0, width);
      for (final child in children) {
        painter.text = TextSpan(text: child.label, style: style);
        painter.layout(maxWidth: labelWidth);
        if (painter.height > labelHeight) labelHeight = painter.height;
      }
      painter.dispose();
      final height = compact
          ? labelHeight + 47
          : (labelHeight + 68).clamp(96.0, double.infinity);
      return Wrap(
        spacing: AppTokens.space,
        runSpacing: AppTokens.space,
        children: [
          for (final child in children)
            SizedBox(width: width, height: height.ceilToDouble(), child: child),
        ],
      );
    },
  );
}
