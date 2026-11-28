import 'package:flutter/material.dart';

import '../../core/themes/startup_tokens.dart';
import '../../core/ui/asset_icon.dart';

class AssistantPreview extends StatelessWidget {
  const AssistantPreview({super.key, required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = StartupPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          scheme.primary.withValues(alpha: .04),
          scheme.surface,
        ),
        border: Border.all(color: scheme.outline),
        borderRadius: BorderRadius.circular(StartupTokens.radius),
      ),
      child: Padding(
        padding: EdgeInsets.all(compact ? 14 : 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SizedBox.square(
                  dimension: 34,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(
                      child: AssetIcon(
                        'sparkle',
                        size: 18,
                        color: scheme.primary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Campus Assistant',
                    style: StartupTokens.text(
                      13,
                      18,
                      weight: FontWeight.w600,
                      color: scheme.primary,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: compact ? 10 : 12),
            Text(
              'Where can I apply for financial aid?',
              style: StartupTokens.text(
                compact ? 15 : 17,
                compact ? 21 : 24,
                weight: FontWeight.w600,
                color: scheme.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            Text.rich(
              const TextSpan(
                text: 'Apply online through the university’s ',
                children: [
                  TextSpan(
                    text: 'Financial Aid Application.',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              style: StartupTokens.text(13, 20, color: palette.muted),
            ),
          ],
        ),
      ),
    );
  }
}
