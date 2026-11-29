import 'package:flutter/material.dart';

import '../../core/ui/app_feature_placeholder.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppFeaturePlaceholder(
      title: 'Community feed coming soon',
      description: 'A place for our campus community to connect.',
      icon: Icons.people_outline_rounded,
    );
  }
}
