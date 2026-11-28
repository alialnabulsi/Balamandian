import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../routing/startup_destination.dart';
import '../../core/themes/startup_tokens.dart';
import '../../core/ui/decorative_art.dart';
import '../../onboarding/widgets/startup_flow.dart';
import 'welcome_actions.dart';
import 'welcome_campus_photo.dart';
import 'welcome_heading.dart';

class GettingStartedScreen extends StatelessWidget {
  const GettingStartedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final nav = StartupNavigation.of(context);
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final canvas = dark ? StartupTokens.navy : scheme.surface;
    return Scaffold(
      backgroundColor: canvas,
      body: LayoutBuilder(
        builder: (context, box) {
          final h = box.maxHeight, w = box.maxWidth;
          final safe = MediaQuery.paddingOf(context);
          final compact = h <= 700;
          final gutter = StartupTokens.gutter(w) + 2;
          return Stack(
            children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: h * .44,
                child: const WelcomeCampusPhoto(),
              ),
              Positioned(
                left: -34,
                bottom: 178,
                child: DecorativeArt.olive(
                  width: 235,
                  height: 144,
                  color: dark ? const Color(0xff0d3555) : scheme.primary,
                  opacity: dark ? .68 : .10,
                  rotation: 23,
                ),
              ),
              SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: h),
                  child: IntrinsicHeight(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        gutter,
                        math.max(14, safe.top),
                        gutter,
                        math.max(36, safe.bottom + 24),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            height: math.max(
                              48,
                              h * (compact ? .31 : .33) - 14,
                            ),
                          ),
                          WelcomeHeading(
                            crestSize: compact ? 88 : (w * .28).clamp(96, 120),
                            titleSize: (w * .089).clamp(32, 38),
                            subtitleSize: (w * .045).clamp(16, 19),
                          ),
                          const Spacer(),
                          SizedBox(height: compact ? 24 : 32),
                          WelcomeActions(
                            onSignIn: nav.busy
                                ? null
                                : () => nav.navigate(StartupDestination.signIn),
                            onSignUp: nav.busy
                                ? null
                                : () => nav.navigate(StartupDestination.signUp),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
