import 'package:flutter/material.dart';

import '../../core/ui/navigation/app_motion.dart';
import '../../../domain/models/guide_models.dart';
import '../../core/themes/app_tokens.dart';

class GuideLocalePicker extends StatelessWidget {
  const GuideLocalePicker({
    super.key,
    required this.locale,
    required this.onChanged,
  });
  final GuideLocale locale;
  final ValueChanged<GuideLocale> onChanged;
  @override
  Widget build(BuildContext context) => PopupMenuButton<GuideLocale>(
    tooltip: 'Content language',
    popUpAnimationStyle: accessibleOverlayMotion(context),
    initialValue: locale,
    onSelected: onChanged,
    itemBuilder: (context) => [
      CheckedPopupMenuItem(
        value: GuideLocale.en,
        checked: locale == GuideLocale.en,
        child: const Text('English'),
      ),
      CheckedPopupMenuItem(
        value: GuideLocale.ar,
        checked: locale == GuideLocale.ar,
        child: const Text('العربية'),
      ),
    ],
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppTokens.touchTarget),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.language_rounded, size: 19),
          const SizedBox(width: 6),
          Text(locale == GuideLocale.en ? 'EN' : 'ع'),
          const Icon(Icons.arrow_drop_down_rounded, size: 18),
        ],
      ),
    ),
  );
}
