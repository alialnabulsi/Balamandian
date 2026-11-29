import 'package:flutter/material.dart';

import '../../core/themes/startup_tokens.dart';
import '../../core/ui/brand.dart';

class AssistantPreview extends StatelessWidget {
  const AssistantPreview({super.key, required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(StartupTokens.radius),
      ),
      child: Padding(
        padding: EdgeInsets.all(compact ? 14 : 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              spacing: 9,
              children: [
                const UniversityCrest(size: 30, decorative: true),
                Expanded(
                  child: Text(
                    'Campus Assistant',
                    style: StartupTokens.text(
                      13,
                      18,
                      weight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: compact ? 12 : 14),
            Text(
              'Where can I apply for financial aid?',
              style: StartupTokens.text(
                compact ? 15 : 16,
                compact ? 21 : 23,
                weight: FontWeight.w600,
                color: scheme.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            Text.rich(
              TextSpan(
                text: 'Apply online through the university’s ',
                children: [
                  TextSpan(
                    text: 'Financial Aid Application.',
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              style: StartupTokens.text(13, 20, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
