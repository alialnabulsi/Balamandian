import 'package:flutter/material.dart';

import '../../core/ui/navigation/app_motion.dart';

class ShellBranchContainer extends StatelessWidget {
  const ShellBranchContainer({
    super.key,
    required this.index,
    required this.branches,
  });

  final int index;
  final List<Widget> branches;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      for (final (position, branch) in branches.indexed)
        Offstage(
          offstage: position != index,
          child: TickerMode(
            enabled: position == index,
            child: SectionFade(
              selection: position,
              active: position == index,
              child: branch,
            ),
          ),
        ),
    ],
  );
}
