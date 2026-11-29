import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

bool reduceAppMotion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context) ||
    View.of(context).platformDispatcher.accessibilityFeatures.reduceMotion;

AnimationStyle? accessibleOverlayMotion(BuildContext context) =>
    reduceAppMotion(context) ? AnimationStyle.noAnimation : null;

Page<void> appContentPage(GoRouterState state, Widget child) =>
    MaterialPage<void>(
      key: state.pageKey,
      name: state.name ?? state.path,
      arguments: {...state.pathParameters, ...state.uri.queryParameters},
      child: child,
      allowSnapshotting: false,
    );

void backTo(BuildContext context, String fallback) {
  final router = GoRouter.maybeOf(context);
  if (router == null) {
    Navigator.maybePop(context);
  } else if (router.canPop()) {
    router.pop();
  } else {
    router.go(fallback);
  }
}

class AppPageTransitionsTheme extends PageTransitionsTheme {
  const AppPageTransitionsTheme();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => reduceAppMotion(context)
      ? child
      : super.buildTransitions(
          route,
          context,
          animation,
          secondaryAnimation,
          child,
        );

  @override
  DelegatedTransitionBuilder? delegatedTransition(TargetPlatform platform) {
    final transition = super.delegatedTransition(platform);
    if (transition == null) return null;
    return (context, animation, secondary, snapshot, child) =>
        reduceAppMotion(context)
        ? child
        : transition(context, animation, secondary, snapshot, child);
  }
}

/// A selection change can fade the current content without replacing its
/// scrollable or keeping an interactive copy of the outgoing content.
class SectionFade extends StatefulWidget {
  const SectionFade({
    super.key,
    required this.selection,
    required this.child,
    this.active = true,
  });

  final Object selection;
  final Widget child;
  final bool active;

  @override
  State<SectionFade> createState() => _SectionFadeState();
}

class _SectionFadeState extends State<SectionFade>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    value: 1,
    duration: const Duration(milliseconds: 150),
  );
  late final _opacity = _controller.drive(
    CurveTween(curve: Curves.easeOut).chain(Tween<double>(begin: .65, end: 1)),
  );

  @override
  void didUpdateWidget(covariant SectionFade oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active &&
        (!oldWidget.active || widget.selection != oldWidget.selection) &&
        !reduceAppMotion(context)) {
      _controller.forward(from: 0);
    } else if (!widget.active) {
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: reduceAppMotion(context) ? kAlwaysCompleteAnimation : _opacity,
    child: widget.child,
  );
}
