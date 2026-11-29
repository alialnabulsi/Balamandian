import 'package:flutter/material.dart';

import '../../core/themes/startup_tokens.dart';
import '../../core/ui/asset_icon.dart';

class ToolTile extends StatelessWidget {
  const ToolTile({
    super.key,
    required this.icon,
    required this.label,
    required this.compact,
    required this.tiny,
    required this.foreground,
    required this.background,
    this.contentOpacity = 1,
  });
  final String icon, label;
  final bool compact, tiny;
  final Color foreground, background;
  final double contentOpacity;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: EdgeInsets.symmetric(
        vertical: tiny
            ? 8
            : compact
            ? 9
            : 11,
        horizontal: 6,
      ),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Opacity(
        opacity: contentOpacity,
        child: Column(
          spacing: 6,
          children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(8),
              ),
              child: AssetIcon(icon, size: 20, color: foreground),
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              style: StartupTokens.text(
                12,
                16,
                color: scheme.onSurface,
                weight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
