import 'package:flutter/material.dart';

import '../../core/ui/brand.dart';

class WelcomeCampusPhoto extends StatelessWidget {
  const WelcomeCampusPhoto({super.key});

  @override
  Widget build(BuildContext context) => ShaderMask(
    blendMode: BlendMode.dstIn,
    shaderCallback: (bounds) => const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      // Make the last photo rows fully transparent even at fractional heights.
      colors: [
        Colors.white,
        Color(0xf6ffffff),
        Color(0xadffffff),
        Color(0x40ffffff),
        Color(0x0affffff),
        Colors.transparent,
      ],
      stops: [.54, .64, .76, .87, .94, .98],
    ).createShader(bounds),
    child: Image.asset(
      StartupAssets.image('onboarding-library-evening'),
      fit: BoxFit.cover,
      alignment: const Alignment(.1, 0),
      excludeFromSemantics: true,
    ),
  );
}
