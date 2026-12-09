import 'dart:math' as math;

import 'package:flutter/material.dart';

/// "80" for whole numbers, "62.5" otherwise.
String formatKpa(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

/// Half-circle pressure gauge with five colour zones and a moving needle.
///
/// The zones are percentages of [maxKpa]:
/// 0-20% red, 20-40% orange, 40-60% yellow, 60-80% light green,
/// 80-100% dark green. Change [maxKpa] and the whole dial follows.
class PressureGauge extends StatelessWidget {
  final double? value;
  final double maxKpa;
  final bool online;

  const PressureGauge({
    super.key,
    required this.value,
    required this.maxKpa,
    this.online = true,
  });

  static const List<Color> zoneColors = [
    Color(0xFFE53935), // red
    Color(0xFFFB8C00), // orange
    Color(0xFFFDD835), // yellow
    Color(0xFF9CCC65), // light green
    Color(0xFF2E9B4A), // dark green
  ];

  static Color zoneColor(double fraction) {
    final i = (fraction.clamp(0.0, 1.0) * 5).floor();
    return zoneColors[i > 4 ? 4 : i];
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final available =
            constraints.maxWidth.isFinite ? constraints.maxWidth : 240.0;
        final width = available.clamp(160.0, 300.0).toDouble();
        final height = width * 0.60;

        final shown = online ? value : null;
        final target = maxKpa <= 0
            ? 0.0
            : ((shown ?? 0) / maxKpa).clamp(0.0, 1.0).toDouble();
        final textColor =
            shown == null ? const Color(0xFF808B96) : zoneColor(target);

        return TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: target),
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeOutCubic,
          builder: (context, animated, _) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: width,
                  height: height,
                  child: CustomPaint(
                    painter: _GaugePainter(
                      fraction: animated,
                      maxKpa: maxKpa,
                      active: shown != null,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  shown == null ? '--' : shown.toStringAsFixed(1),
                  style: TextStyle(
                    fontSize: width * 0.15,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                    height: 1,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _GaugePainter extends CustomPainter {
  final double fraction;
  final double maxKpa;
  final bool active;

  _GaugePainter({
    required this.fraction,
    required this.maxKpa,
    required this.active,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final stroke = w * 0.085;
    final labelPad = w * 0.10;
    final center = Offset(w / 2, size.height * 0.90);
    final radius = math.min(
      w / 2 - stroke / 2 - labelPad,
      center.dy - stroke / 2 - labelPad,
    );
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Five colour zones, each 20% of the scale.
    const gap = 0.03;
    final zonePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;
    for (var i = 0; i < 5; i++) {
      zonePaint.color = PressureGauge.zoneColors[i];
      canvas.drawArc(
        rect,
        math.pi + i * math.pi / 5 + gap / 2,
        math.pi / 5 - gap,
        false,
        zonePaint,
      );
    }

    // Thin inner guide line.
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius - stroke / 2 - 5),
      math.pi,
      math.pi,
      false,
      Paint()
        ..color = const Color(0xFF2A3F52)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    // Scale labels at every zone border: 0, 20%, 40%, 60%, 80%, 100%.
    final fontSize = (w * 0.045).clamp(9.0, 12.0).toDouble();
    for (var i = 0; i <= 5; i++) {
      final angle = math.pi + i * math.pi / 5;
      final r = radius + stroke / 2 + fontSize * 0.9;
      final p = center + Offset(math.cos(angle), math.sin(angle)) * r;
      final tp = TextPainter(
        text: TextSpan(
          text: formatKpa(maxKpa * i / 5),
          style: TextStyle(
            fontSize: fontSize,
            color: const Color(0xFFAAB8C4),
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(p.dx - tp.width / 2, p.dy - tp.height / 2));
    }

    // Needle.
    final needleAngle = math.pi + fraction.clamp(0.0, 1.0) * math.pi;
    final dir = Offset(math.cos(needleAngle), math.sin(needleAngle));
    final side = Offset(-dir.dy, dir.dx);
    final length = radius - stroke * 0.1;
    final baseHalf = stroke * 0.32;
    final tip = center + dir * length;
    final needle = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(center.dx + side.dx * baseHalf, center.dy + side.dy * baseHalf)
      ..lineTo(center.dx - dir.dx * stroke * 0.6,
          center.dy - dir.dy * stroke * 0.6)
      ..lineTo(center.dx - side.dx * baseHalf, center.dy - side.dy * baseHalf)
      ..close();

    canvas.drawPath(
      needle.shift(const Offset(0, 2)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.4)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawPath(
      needle,
      Paint()
        ..color = active ? Colors.white : const Color(0xFF808B96)
        ..style = PaintingStyle.fill,
    );

    // Hub.
    canvas.drawCircle(center, stroke * 0.62, Paint()..color = Colors.white);
    canvas.drawCircle(
        center, stroke * 0.40, Paint()..color = const Color(0xFF172633));
  }

  @override
  bool shouldRepaint(covariant _GaugePainter old) =>
      old.fraction != fraction ||
      old.maxKpa != maxKpa ||
      old.active != active;
}
