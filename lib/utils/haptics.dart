import 'package:flutter/services.dart';

/// Centralized tactile feedback helpers so the intensity of every
/// micro-interaction in the app can be tuned from one place.
class Haptics {
  Haptics._();

  /// Light tap feel for primary CTA presses.
  static void tap() => HapticFeedback.lightImpact();

  /// Crisp selection tick for vehicle picks, stepper changes and switches.
  static void selection() => HapticFeedback.selectionClick();

  /// Slightly stronger confirmation when a trip or calculation completes.
  static void success() => HapticFeedback.mediumImpact();
}
