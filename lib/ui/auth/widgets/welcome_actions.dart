import 'package:flutter/material.dart';

import '../../core/themes/startup_tokens.dart';
import '../../core/ui/action_button.dart';

class WelcomeActions extends StatelessWidget {
  const WelcomeActions({super.key, this.onSignIn, this.onSignUp});

  final VoidCallback? onSignIn, onSignUp;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final palette = StartupPalette.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ActionButton(
          label: 'Log in with SIS',
          icon: null,
          radius: 8,
          minHeight: 48,
          bold: true,
          background: dark ? scheme.tertiary : scheme.primary,
          foreground: dark ? scheme.onTertiary : scheme.onPrimary,
          onPressed: onSignIn,
        ),
        const SizedBox(height: 4),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 2,
          children: [
            Text(
              'New here?',
              style: StartupTokens.text(14, 20, color: palette.muted),
            ),
            TextButton(
              onPressed: onSignUp,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                minimumSize: const Size(0, StartupTokens.tapSize),
                foregroundColor: dark
                    ? StartupTokens.entryLink
                    : palette.success,
                textStyle: StartupTokens.text(14, 20, weight: FontWeight.w600),
              ),
              child: const Text(
                'Sign up with SIS',
                style: TextStyle(
                  decoration: TextDecoration.underline,
                  decorationThickness: 1,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
