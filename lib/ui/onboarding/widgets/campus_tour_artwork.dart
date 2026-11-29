import 'package:flutter/material.dart';

import '../../core/ui/decorative_art.dart';

class CampusTourArtwork extends StatelessWidget {
  const CampusTourArtwork({super.key, required this.height});

  static const photo = 'assets/onboarding/images/onboarding-main-campus.png';
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: height,
      child: Stack(
        children: [
          Positioned(
            top: 40,
            right: 8,
            child: SizedBox.square(
              dimension: 216,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: scheme.primaryContainer,
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (bounds) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Colors.black,
                  Colors.black,
                  Colors.transparent,
                ],
                stops: [0, .10, .76, 1],
              ).createShader(bounds),
              child: Image.asset(
                photo,
                fit: BoxFit.cover,
                alignment: const Alignment(-.04, -.08),
                semanticLabel: 'The main University of Balamand campus, with its fountain and central walkway',
              ),
            ),
          ),
          Positioned(
            left: -36,
            top: -8,
            child: DecorativeArt.rays(
              width: 172,
              height: 112,
              color: scheme.primary,
              opacity: .11,
              rotation: -18,
            ),
          ),
          const Positioned(
            bottom: 6,
            left: 20,
            child: DecorativeArt.olive(
              width: 94,
              height: 54,
              color: Color(0xff7fa36a),
              rotation: -12,
            ),
          ),
        ],
      ),
    );
  }
}
