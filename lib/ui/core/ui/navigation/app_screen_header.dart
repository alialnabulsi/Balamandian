import 'package:flutter/material.dart';

class AppScreenHeader extends StatelessWidget implements PreferredSizeWidget {
  const AppScreenHeader({
    super.key,
    required this.title,
    this.onBack,
    this.backTooltip,
    this.titleLeading,
    this.primary = true,
    this.actions = const [],
  });

  final String title;
  final VoidCallback? onBack;
  final String? backTooltip;
  final Widget? titleLeading;
  final bool primary;
  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) => AppBar(
    primary: primary,
    backgroundColor: Theme.of(context).colorScheme.surface,
    centerTitle: false,
    leading: backTooltip == null
        ? BackButton(onPressed: onBack)
        : IconButton(
            tooltip: backTooltip,
            onPressed: onBack,
            icon: const BackButtonIcon(),
          ),
    titleSpacing: 4,
    title: titleLeading == null
        ? Text(title, maxLines: 1, overflow: TextOverflow.ellipsis)
        : Row(
            spacing: 8,
            children: [
              titleLeading!,
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
    actions: actions,
  );
}
