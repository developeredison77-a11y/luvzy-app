import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import '../../../../../shared/widgets/skeletons.dart';

/// One member in the stories rail: the photo in a gradient ring (grey once
/// every story was seen) with the name below. Like Instagram, the ring is
/// split into one piece per story when there are several.
class StoryRingTile extends StatelessWidget {
  const StoryRingTile({
    required this.label,
    required this.memberName,
    required this.onTap,
    this.photoUrl,
    this.viewed = false,
    this.addBadge = false,
    this.segments = 1,
    super.key,
  });

  /// Shown under the ring.
  final String label;

  /// Whose photo (and initial) the ring holds.
  final String memberName;
  final String? photoUrl;
  final bool viewed;

  /// Shows a small pink plus on the ring (the "add a story" cue).
  final bool addBadge;

  /// How many stories the ring stands for: one ring piece each.
  final int segments;
  final VoidCallback onTap;

  static const width = 78.0;

  /// The ring's outer size.
  static const ringSize = 62.0;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final segmented = segments > 1;
    Widget ring(AppColors colors) {
      final circle = Container(
        width: ringSize,
        height: ringSize,
        padding: const EdgeInsets.all(2.5),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: viewed || segmented ? null : Palette.gradient,
          color: viewed && !segmented ? colors.surfaceHigh : null,
          boxShadow: viewed ? null : Glass.glow(alpha: .35, blur: 14),
        ),
        child: Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colors.background,
          ),
          child: MemberAvatar(name: memberName, photoUrl: photoUrl, size: 54),
        ),
      );
      if (!segmented) return circle;
      return CustomPaint(
        key: const ValueKey('story-ring-segments'),
        painter: _SegmentedRing(
          segments: segments,
          color: viewed ? colors.surfaceHigh : null,
          gradient: viewed ? null : Palette.gradient,
        ),
        child: circle,
      );
    }

    final badge = Positioned(
      right: 0,
      bottom: 0,
      child: Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Palette.pink,
          border: Border.all(color: colors.background, width: 2),
        ),
        child: const Icon(Icons.add_rounded, size: 14, color: Palette.white),
      ),
    );
    return SizedBox(
      width: width,
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Column(
            children: [
              if (addBadge)
                Stack(clipBehavior: Clip.none, children: [ring(colors), badge])
              else
                ring(colors),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Styles.quicksand11.copyWith(color: colors.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The ring split into [segments] pieces with small gaps, starting at the
/// top and going clockwise.
class _SegmentedRing extends CustomPainter {
  _SegmentedRing({required this.segments, this.color, this.gradient});

  final int segments;
  final Color? color;
  final Gradient? gradient;

  static const _stroke = 2.5;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke;
    final fill = gradient;
    if (fill != null) {
      paint.shader = fill.createShader(rect);
    } else {
      paint.color = color ?? Colors.grey;
    }
    final sweep = 2 * math.pi / segments;
    final gap = math.min(0.12, sweep * .35);
    final arc = rect.deflate(_stroke / 2);
    for (var i = 0; i < segments; i++) {
      canvas.drawArc(
        arc,
        -math.pi / 2 + i * sweep + gap / 2,
        sweep - gap,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_SegmentedRing oldDelegate) =>
      oldDelegate.segments != segments ||
      oldDelegate.color != color ||
      oldDelegate.gradient != gradient;
}

/// The stories strip while it loads: a row of round photo placeholders with
/// a name line under each, the same size and spacing as [StoryRingTile]s.
/// It clips at the edge like the real strip.
class StoryStripSkeleton extends StatelessWidget {
  const StoryStripSkeleton({super.key});

  /// The strip's height (the loaded rail's list is as tall).
  static const height = 100.0;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      key: const ValueKey('story-strip-skeleton'),
      height: height,
      child: ClipRect(
        child: OverflowBox(
          alignment: AlignmentDirectional.centerStart,
          maxWidth: double.infinity,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < 8; i++)
                const SizedBox(
                  width: StoryRingTile.width,
                  child: Column(
                    children: [
                      SkeletonCircle(size: StoryRingTile.ringSize),
                      SizedBox(height: 5),
                      // The name line: as tall as the label, a bit narrower.
                      SizedBox(
                        height: 14,
                        child: Center(
                          child: SkeletonLine(width: 46, height: 9),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
