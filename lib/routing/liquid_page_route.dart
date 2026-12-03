import 'package:flutter/material.dart';

/// Universal PageTransitionsBuilder to apply liquid cubic transitions to the whole app theme.
class LiquidPageTransitionsBuilder extends PageTransitionsBuilder {
  const LiquidPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final secondaryDrive =
        CurvedAnimation(parent: secondaryAnimation, curve: Curves.easeOutCubic);
    final drive = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
    final fadeThrough = CurvedAnimation(
      parent: animation,
      curve: const Interval(0.15, 1.0, curve: Curves.easeOutCubic),
    );

    return FadeTransition(
      opacity: Tween<double>(begin: 1.0, end: 0.4).animate(secondaryDrive),
      child: SlideTransition(
        position: Tween<Offset>(begin: Offset.zero, end: const Offset(-0.06, 0))
            .animate(secondaryDrive),
        child: FadeTransition(
          opacity: fadeThrough,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.12, 0.02),
              end: Offset.zero,
            ).animate(drive),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Shared-element friendly page transition: the incoming page glides in with
/// an [Curves.easeOutCubic] / [Curves.fastOutSlowIn] flavored slide while both
/// pages cross-fade (subtle fade-through).
class LiquidPageRoute<T> extends PageRouteBuilder<T> {
  LiquidPageRoute({
    required WidgetBuilder builder,
    super.settings,
  }) : super(
          transitionDuration: const Duration(milliseconds: 420),
          reverseTransitionDuration: const Duration(milliseconds: 340),
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            const builderInstance = LiquidPageTransitionsBuilder();
            return builderInstance.buildTransitions(
              PageRouteBuilder<T>(pageBuilder: (_, _, _) => const SizedBox()),
              context,
              animation,
              secondaryAnimation,
              child,
            );
          },
        );
}
