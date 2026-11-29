import 'package:flutter/material.dart';

import '../../core/themes/app_tokens.dart';

/// A complete tappable shortcut, with status conveyed visually and to readers.
class ToolShortcut extends StatelessWidget {
  const ToolShortcut({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.availabilityLabel,
    this.compact = false,
  });
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final String? availabilityLabel;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final text = Text(
      label,
      textAlign: TextAlign.center,
      style: theme.textTheme.labelLarge,
    );
    return Semantics(
      button: true,
      enabled: onPressed != null,
      onTap: onPressed,
      label: label,
      hint: availabilityLabel,
      excludeSemantics: true,
      child: Tooltip(
        message: availabilityLabel == null
            ? label
            : '$label: $availabilityLabel',
        child: FilledButton.tonal(
          onPressed: onPressed,
          style: FilledButton.styleFrom(
            minimumSize: const Size.square(AppTokens.touchTarget),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppTokens.controlRadius),
              side: BorderSide(color: colors.outlineVariant),
            ),
            backgroundColor: colors.surfaceContainerLow,
            foregroundColor: colors.onSurface,
          ),
          child: compact
              ? Column(
                  spacing: 6,
                  children: [
                    Icon(icon, size: 21, color: colors.primary),
                    text,
                  ],
                )
              : Column(
                  children: [
                    SizedBox(
                      width: 48,
                      height: 40,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: colors.primaryContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              icon,
                              size: 24,
                              color: colors.onPrimaryContainer,
                            ),
                          ),
                          if (availabilityLabel != null)
                            PositionedDirectional(
                              end: 0,
                              bottom: 0,
                              child: Icon(
                                Icons.lock_outline_rounded,
                                size: 14,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppTokens.space),
                    text,
                  ],
                ),
        ),
      ),
    );
  }
}
