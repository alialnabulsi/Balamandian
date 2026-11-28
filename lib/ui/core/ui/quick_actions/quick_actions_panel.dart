import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../themes/shell_tokens.dart';
import 'app_quick_action.dart';

class QuickActionsPanel extends StatelessWidget {
  const QuickActionsPanel({
    super.key,
    required this.insets,
    required this.animation,
    required this.onClose,
    required this.children,
  });

  final Offset insets;
  final Animation<double> animation;
  final VoidCallback onClose;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final colors = Theme.of(context).colorScheme;
    const radius = ShellTokens.actionSize / 2;
    final right = math.max(padding.right + 12, insets.dx - radius);
    final bottom = math.max(padding.bottom + 12, insets.dy - radius);
    final progress = animation.drive(CurveTween(curve: Curves.easeOutCubic));
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: 'Quick actions',
      explicitChildNodes: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final panelBottom = bottom + ShellTokens.actionSize + 10;
          return Stack(
            children: [
              Positioned(
                right: right,
                bottom: panelBottom,
                width: (constraints.maxWidth - right - padding.left - 12)
                    .clamp(0, 240)
                    .toDouble(),
                child: FadeTransition(
                  opacity: progress,
                  child: SlideTransition(
                    position: progress.drive(
                      Tween(begin: const Offset(0, .04), end: Offset.zero),
                    ),
                    child: Material(
                      color: colors.surface,
                      elevation: 4,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: BorderSide(color: colors.outlineVariant),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: math.max(
                            0,
                            constraints.maxHeight -
                                panelBottom -
                                padding.top -
                                12,
                          ),
                        ),
                        child: ListView(
                          primary: false,
                          shrinkWrap: true,
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          children: children,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: right,
                bottom: bottom,
                child: AppQuickAction(
                  icon: Icons.close_rounded,
                  tooltip: 'Close quick actions',
                  diameter: ShellTokens.actionSize,
                  primary: true,
                  autofocus: true,
                  onPressed: onClose,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
