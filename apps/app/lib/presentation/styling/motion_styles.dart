import 'package:flutter/animation.dart';

/// Durations for UI motion only. Timers, debounces and network timeouts are not motion and keep raw durations.
class MotionDurations {
  static const Duration quick = Duration(milliseconds: 150);
  static const Duration standard = Duration(milliseconds: 300);
  static const Duration shimmer = Duration(milliseconds: 1500);

  /// Per-row delay for a staggered skeleton sweep.
  static const Duration stagger = Duration(milliseconds: 120);
}

class MotionCurves {
  static const Curve standard = Curves.easeOutCubic;
  static const Curve inOut = Curves.easeInOutCubic;
}
