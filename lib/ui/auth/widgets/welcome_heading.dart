import 'package:flutter/material.dart';

import '../../core/themes/startup_tokens.dart';
import '../../core/ui/crest_coin.dart';

class WelcomeHeading extends StatelessWidget {
  const WelcomeHeading({
    super.key,
    required this.crestSize,
    required this.titleSize,
    required this.subtitleSize,
  });

  final double crestSize, titleSize, subtitleSize;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(child: CrestCoin(size: crestSize)),
        const SizedBox(height: 14),
        Text(
          'UNIVERSITY OF BALAMAND',
          textAlign: TextAlign.center,
          style: StartupTokens.text(
            10,
            16,
            color: scheme.primary,
            weight: FontWeight.w600,
            spacing: 1.9,
          ),
        ),
        const SizedBox(height: 6),
        Semantics(
          header: true,
          namesRoute: true,
          child: Text(
            'Balamandian',
            textAlign: TextAlign.center,
            style: StartupTokens.text(
              titleSize,
              titleSize * 1.14,
              weight: FontWeight.w700,
              color: dark ? Colors.white : scheme.onSurface,
              spacing: -1,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Your campus. Your people.\nYour place.',
          textAlign: TextAlign.center,
          style: StartupTokens.text(
            subtitleSize,
            subtitleSize * 1.45,
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
