import 'package:flutter/material.dart';

import '../../../domain/models/guide_models.dart';
import '../../core/themes/app_tokens.dart';

class GuideSectionTile extends StatelessWidget {
  const GuideSectionTile({
    super.key,
    required this.section,
    required this.onOpen,
  });
  final GuideSection section;
  final VoidCallback onOpen;

  IconData get _icon => switch (section.slug) {
    'getting-started' => Icons.explore_outlined,
    'academics' => Icons.school_outlined,
    'registrar-documents' => Icons.description_outlined,
    'tuition-financial-support' => Icons.account_balance_wallet_outlined,
    'library' || 'library-services' => Icons.local_library_outlined,
    'student-services' => Icons.support_agent_rounded,
    'digital-university-services' => Icons.devices_outlined,
    'campus-life-facilities' => Icons.location_city_outlined,
    _ => section.hasChildren ? Icons.folder_outlined : Icons.menu_book_outlined,
  };
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppTokens.space),
    child: Material(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(AppTokens.controlRadius),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
        leading: Icon(_icon, color: Theme.of(context).colorScheme.primary),
        title: Text(
          section.label,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onOpen,
      ),
    ),
  );
}
