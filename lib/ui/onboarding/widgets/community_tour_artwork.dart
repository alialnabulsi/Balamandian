import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/themes/startup_tokens.dart';
import '../../core/ui/brand.dart';
import '../../core/ui/decorative_art.dart';

class CommunityTourArtwork extends StatelessWidget {
  const CommunityTourArtwork({super.key, required this.height});

  static const _photoTop = 36.0;
  static const _photoBottom = 42.0;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        final photoHeight = height - _photoTop - _photoBottom;
        return Stack(
          children: [
            Positioned(
              top: 17,
              right: 14,
              child: SizedBox.square(
                dimension: (width * .37).clamp(104, 145),
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: StartupTokens.yellow,
                  ),
                ),
              ),
            ),
            Positioned(
              top: _photoTop,
              left: 0,
              right: 0,
              bottom: _photoBottom,
              child: ClipRRect(
                borderRadius: BorderRadius.only(
                  topLeft: Radius.elliptical(width * .48, photoHeight * .34),
                  topRight: Radius.elliptical(width * .50, photoHeight * .31),
                  bottomRight: Radius.elliptical(
                    width * .08,
                    photoHeight * .12,
                  ),
                  bottomLeft: Radius.elliptical(width * .10, photoHeight * .10),
                ),
                child: Image.asset(
                  StartupAssets.image('onboarding-community-fair'),
                  fit: BoxFit.cover,
                  alignment: const Alignment(.02, 0),
                  semanticLabel: 'Students gathering at the University of Balamand club fair',
                ),
              ),
            ),
            const Positioned(
              top: 6,
              left: 8,
              child: DecorativeArt.olive(
                width: 86,
                color: Color(0xff7fa36a),
                rotation: -12,
              ),
            ),
            Positioned(
              right: 22,
              bottom: 12,
              child: Transform.rotate(
                angle: -math.pi / 10,
                child: Row(
                  children: [
                    for (final angle in [28, 0, -28])
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3.5),
                        child: Transform.translate(
                          offset: Offset(0, angle == 0 ? 0 : 4),
                          child: Transform.rotate(
                            angle: angle * math.pi / 180,
                            child: const SizedBox(
                              width: 3,
                              height: 14,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: StartupTokens.green,
                                  borderRadius: BorderRadius.all(
                                    Radius.circular(2),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}
