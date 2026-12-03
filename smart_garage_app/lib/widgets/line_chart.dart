import 'dart:math' as math;
import 'package:flutter/material.dart';

// A simple line chart: grid, min/max labels, gradient fill,
// an optional dashed threshold line, and a dot on the latest value.
class LineChart extends StatelessWidget {
  final List<double> values;
  final Color color;
  final double? threshold;
  final double height;
  final double? minValue, maxValue;

  const LineChart({
    super.key,
    required this.values,
    required this.color,
    this.threshold,
    this.height = 140,
    this.minValue,
    this.maxValue,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _LinePainter(
          values: values,
          color: color,
          threshold: threshold,
          minValue: minValue,
          maxValue: maxValue,
          gridColor: cs.outlineVariant,
          textColor: cs.onSurfaceVariant,
          thresholdColor: cs.error,
        ),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  final List<double> values;
  final Color color, gridColor, textColor, thresholdColor;
  final double? threshold;
  final double? minValue, maxValue;

  _LinePainter({
    required this.values,
    required this.color,
    required this.gridColor,
    required this.textColor,
    required this.thresholdColor,
    this.threshold,
    this.minValue,
    this.maxValue,
  });

  void _label(Canvas canvas, String text, Offset offset) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: TextStyle(color: textColor, fontSize: 10)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, offset);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;

    const padL = 36.0, padT = 6.0, padB = 6.0;
    final w = size.width - padL;
    final h = size.height - padT - padB;

    // Value range (include the threshold so its line is always visible)
    var minV = values.reduce(math.min);
    var maxV = values.reduce(math.max);
    if (minValue != null) minV = minValue!;
    if (maxValue != null) maxV = maxValue!;
    if (threshold != null) {
      minV = math.min(minV, threshold!);
      maxV = math.max(maxV, threshold!);
    }
    if (maxV - minV < 1) maxV = minV + 1;

    double x(int i) => padL + w * i / (values.length - 1);
    double y(double v) => padT + h * (1 - (v - minV) / (maxV - minV));

    // Horizontal grid lines (top, middle, bottom)
    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final gy = padT + h * i / 2;
      canvas.drawLine(Offset(padL, gy), Offset(size.width, gy), grid);
    }
    _label(canvas, maxV.round().toString(), const Offset(0, 0));
    _label(canvas, minV.round().toString(), Offset(0, padT + h - 12));

    // Gradient fill under the line
    final line = Path()..moveTo(x(0), y(values[0]));
    for (var i = 1; i < values.length; i++) {
      line.lineTo(x(i), y(values[i]));
    }
    final fill = Path.from(line)
      ..lineTo(x(values.length - 1), padT + h)
      ..lineTo(x(0), padT + h)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withAlpha(80), color.withAlpha(0)],
        ).createShader(Rect.fromLTWH(padL, padT, w, h)),
    );

    // Dashed threshold line
    if (threshold != null) {
      final ty = y(threshold!);
      final dash = Paint()
        ..color = thresholdColor
        ..strokeWidth = 1.5;
      for (var dx = padL; dx < size.width; dx += 10) {
        canvas.drawLine(Offset(dx, ty), Offset(math.min(dx + 5, size.width), ty), dash);
      }
    }

    // The line itself, then a dot on the latest value
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(
        Offset(x(values.length - 1), y(values.last)), 4, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) => true;
}
