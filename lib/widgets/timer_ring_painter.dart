import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Draws the hero timer ring: a full hairline track circle plus a clockwise
/// progress arc starting at 12 o'clock with a round cap.
///
/// Pure [CustomPainter] with zero dependencies beyond Flutter so it renders
/// identically everywhere and is trivially testable.
class TimerRingPainter extends CustomPainter {
  const TimerRingPainter({
    required this.progress,
    required this.activeColor,
    required this.trackColor,
    this.strokeWidth = 3.0,
  });

  /// Elapsed fraction of the current phase, clamped to 0..1.
  final double progress;

  /// Colour of the elapsed arc (the active mode accent).
  final Color activeColor;

  /// Colour of the full track circle.
  final Color trackColor;

  /// Stroke width of the progress arc.
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double radius =
        (math.min(size.width, size.height) - strokeWidth) / 2;

    // Full hairline track.
    final Paint trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = trackColor;
    canvas.drawCircle(center, radius, trackPaint);

    // Clockwise progress arc from -pi/2 (12 o'clock) with a round cap.
    final double clamped = progress.clamp(0.0, 1.0);
    if (clamped > 0.0) {
      final Paint arcPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..color = activeColor;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * clamped,
        false,
        arcPaint,
      );
    }
  }

  @override
  bool shouldRepaint(TimerRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.strokeWidth != strokeWidth;
}