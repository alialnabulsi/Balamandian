import 'package:flutter/material.dart';

import '../../core/ui/navigation/app_motion.dart';
import '../../core/ui/navigation/app_screen_header.dart';

class ToolFrame extends StatelessWidget {
  const ToolFrame({
    super.key,
    required this.title,
    required this.child,
    this.onBack,
    this.actions = const [],
    this.maxWidth = 1000,
  });

  final String title;
  final Widget child;
  final VoidCallback? onBack;
  final List<Widget> actions;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Theme.of(context).colorScheme.surface,
    appBar: AppScreenHeader(
      title: title,
      backTooltip: 'Back to Tools',
      onBack: onBack ?? () => backTo(context, '/tools'),
      actions: actions,
    ),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: child,
        ),
      ),
    ),
  );
}
