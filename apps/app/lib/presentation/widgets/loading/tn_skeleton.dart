import 'dart:async';

import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:material_ui/material_ui.dart';
import 'package:team_notes/presentation/hooks/use_reduced_motion.dart';
import 'package:team_notes/presentation/styling/motion_styles.dart';
import 'package:team_notes/presentation/styling/radius_styles.dart';
import 'package:team_notes/presentation/styling/size_styles.dart';
import 'package:team_notes/presentation/styling/spacing_styles.dart';
import 'package:team_notes/presentation/styling/tn_theme.dart';

/// One sweeping placeholder block. [delay] staggers a column so the sweep reads as one motion down the list.
class TnSkeleton extends HookWidget {
  const TnSkeleton({super.key, this.height = SizeStyles.listRowMinHeight, this.delay = Duration.zero});

  final double height;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = useReducedMotion();
    final controller = useAnimationController(duration: MotionDurations.shimmer);

    useEffect(() {
      if (reduceMotion) {
        controller.stop();
        return null;
      }
      final timer = Timer(delay, controller.repeat);
      return timer.cancel;
    }, [reduceMotion]);

    final base = context.color.surfaceContainerHigh;
    final highlight = context.color.surfaceContainerHighest;

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => Container(
        height: height,
        decoration: BoxDecoration(
          borderRadius: RadiusStyles.borderRadiusMediumLarge,
          color: reduceMotion ? base : null,
          gradient: reduceMotion
              ? null
              : LinearGradient(
                  begin: Alignment(-1 + 2 * controller.value, 0),
                  end: Alignment(1 + 2 * controller.value, 0),
                  colors: [base, highlight, base],
                ),
        ),
      ),
    );
  }
}

class TnSkeletonList extends StatelessWidget {
  const TnSkeletonList({super.key, this.itemCount = 4});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(SpacingStyles.mediumSpacing),
      physics: const NeverScrollableScrollPhysics(),
      itemCount: itemCount,
      separatorBuilder: (_, _) => const SizedBox(height: SpacingStyles.compactSpacing),
      itemBuilder: (context, index) => TnSkeleton(delay: MotionDurations.stagger * index),
    );
  }
}
