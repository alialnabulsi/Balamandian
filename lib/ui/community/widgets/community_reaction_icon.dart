import 'package:flutter/material.dart';

class CommunityReactionIcon extends StatelessWidget {
  const CommunityReactionIcon({
    super.key,
    required this.icon,
    this.color,
    this.size = 23,
  });

  final IconData icon;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 170),
    switchInCurve: Curves.easeOutCubic,
    transitionBuilder: (child, animation) => FadeTransition(
      opacity: animation,
      child: ScaleTransition(
        scale: animation.drive(Tween(begin: .75, end: 1.0)),
        child: child,
      ),
    ),
    child: Icon(icon, key: ValueKey(icon), color: color, size: size),
  );
}
