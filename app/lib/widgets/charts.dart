import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:stude_core/stude_core.dart';

import '../theme.dart';

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

void _text(
  Canvas canvas,
  String t,
  Offset at, {
  double size = 10,
  Color color = C.mute,
  FontWeight w = FontWeight.w600,
  bool centered = false,
  bool rightAligned = false,
}) {
  final tp = TextPainter(
    text: TextSpan(
      text: t,
      style: TextStyle(fontSize: size, color: color, fontWeight: w),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  var dx = at.dx;
  if (centered) dx -= tp.width / 2;
  if (rightAligned) dx -= tp.width;
  tp.paint(canvas, Offset(dx, at.dy));
}

/// GitHub-style activity map: weeks as columns, Monday to Sunday as rows.
class Heatmap extends StatelessWidget {
  const Heatmap({super.key, required this.weeks});

  final List<List<HeatCell>> weeks;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) {
          const labelW = 16.0;
          const topH = 20.0;
          final cell = (c.maxWidth - labelW) / weeks.length;
          return SizedBox(
            width: c.maxWidth,
            height: topH + cell * 7,
            child: CustomPaint(painter: _HeatPainter(weeks, cell, labelW, topH)),
          );
        },
      );
}

class _HeatPainter extends CustomPainter {
  _HeatPainter(this.weeks, this.cell, this.labelW, this.topH);

  final List<List<HeatCell>> weeks;
  final double cell;
  final double labelW;
  final double topH;

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 2.5;
    const rows = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    for (var d = 0; d < 7; d++) {
      _text(canvas, rows[d], Offset(0, topH + d * cell + cell * 0.1), size: 9);
    }
    for (var w = 0; w < weeks.length; w++) {
      final x = labelW + w * cell;
      final first = weeks[w].first.date;
      if (w == 0 || first.day <= 7) {
        _text(canvas, _months[first.month - 1], Offset(x, 2), size: 10);
      }
      for (var d = 0; d < 7; d++) {
        final h = weeks[w][d];
        if (h.isFuture) continue;
        final r = RRect.fromRectAndRadius(
          Rect.fromLTWH(x, topH + d * cell, cell - gap, cell - gap),
          const Radius.circular(3),
        );
        canvas.drawRRect(r, Paint()..color = C.heat[h.level]);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HeatPainter old) => old.weeks != weeks;
}

/// Orange bar chart with a tooltip on the biggest day (weekly usage reference).
class WeeklyBars extends StatelessWidget {
  const WeeklyBars({
    super.key,
    required this.values,
    required this.labels,
    this.unit = 'min',
  });

  final List<int> values;
  final List<String> labels;
  final String unit;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 210,
        width: double.infinity,
        child: CustomPaint(painter: _BarsPainter(values, labels, unit)),
      );
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.values, this.labels, this.unit);

  final List<int> values;
  final List<String> labels;
  final String unit;

  @override
  void paint(Canvas canvas, Size size) {
    const left = 34.0;
    const bottom = 24.0;
    const top = 28.0;
    final maxV = values.isEmpty ? 0 : values.reduce(math.max);
    final niceMax = math.max(100, (maxV / 100).ceil() * 100);
    final chartH = size.height - bottom - top;
    final chartW = size.width - left;
    final grid = Paint()
      ..color = const Color(0xFFE6E1DA)
      ..strokeWidth = 1;

    for (var i = 0; i <= 4; i++) {
      final y = top + chartH * (1 - i / 4);
      canvas.drawLine(Offset(left, y), Offset(size.width, y), grid);
      _text(
        canvas,
        '${(niceMax * i / 4).round()}',
        Offset(left - 6, y - 6),
        size: 10,
        rightAligned: true,
      );
    }

    final slot = chartW / values.length;
    final barW = slot * 0.42;
    var maxIdx = 0;
    for (var i = 0; i < values.length; i++) {
      if (values[i] > values[maxIdx]) maxIdx = i;
    }
    for (var i = 0; i < values.length; i++) {
      final h = chartH * values[i] / niceMax;
      final cx = left + slot * i + slot / 2;
      final rect = Rect.fromLTWH(cx - barW / 2, top + chartH - h, barW, h);
      final color =
          (i == maxIdx && values[i] > 0) ? C.heat[4] : const Color(0xFFF9A66B);
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          rect,
          topLeft: const Radius.circular(4),
          topRight: const Radius.circular(4),
        ),
        Paint()..color = color,
      );
      _text(
        canvas,
        labels[i],
        Offset(cx, size.height - bottom + 6),
        size: 10,
        centered: true,
      );
      if (i == maxIdx && values[i] > 0) {
        final label = '${values[i]} $unit';
        final tw = label.length * 6.0 + 14;
        final tipRect = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(cx, rect.top - 14),
            width: tw,
            height: 18,
          ),
          const Radius.circular(9),
        );
        canvas.drawRRect(tipRect, Paint()..color = C.heat[1]);
        _text(
          canvas,
          label,
          Offset(cx, rect.top - 22),
          size: 9.5,
          color: C.heat[4],
          centered: true,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BarsPainter old) => old.values != values;
}

class PillBarItem {
  const PillBarItem(this.label, this.value, this.color);

  final String label;

  /// 0..1
  final double value;
  final Color color;
}

/// Tall rounded pill bars with the percentage inside (emotions reference).
class PillBars extends StatelessWidget {
  const PillBars({super.key, required this.items, this.height = 220});

  final List<PillBarItem> items;
  final double height;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          for (final it in items)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Column(
                  children: [
                    Container(
                      height: height,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEDECE9),
                        borderRadius: BorderRadius.circular(40),
                      ),
                      alignment: Alignment.bottomCenter,
                      child: FractionallySizedBox(
                        heightFactor: it.value.clamp(0.16, 1.0).toDouble(),
                        widthFactor: 1,
                        child: Container(
                          alignment: Alignment.bottomCenter,
                          padding: const EdgeInsets.only(bottom: 14),
                          decoration: BoxDecoration(
                            color: it.color,
                            borderRadius: BorderRadius.circular(40),
                          ),
                          child: Text(
                            '${(it.value * 100).round()}%',
                            style: ts(12, w: FontWeight.w700, c: Colors.white),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      it.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ts(12, c: C.stone),
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
}

/// Smooth line chart with a highlighted last point.
class CurveChart extends StatelessWidget {
  const CurveChart({
    super.key,
    required this.values,
    this.color = C.coral,
    this.tooltipColor = C.coral,
    this.height = 110,
    this.unit = 'min',
    this.dark = false,
  });

  final List<int> values;
  final Color color;
  final Color tooltipColor;
  final double height;
  final String unit;
  final bool dark;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(
          painter: _CurvePainter(values, color, tooltipColor, unit, dark),
        ),
      );
}

class _CurvePainter extends CustomPainter {
  _CurvePainter(this.values, this.color, this.tip, this.unit, this.dark);

  final List<int> values;
  final Color color;
  final Color tip;
  final String unit;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final maxV = math.max(1, values.reduce(math.max));
    const padTop = 26.0;
    const padBottom = 6.0;
    final h = size.height - padTop - padBottom;
    final dx = size.width / (values.length - 1);
    Offset pt(int i) =>
        Offset(i * dx, padTop + h * (1 - values[i] / maxV));

    final line = Path()..moveTo(pt(0).dx, pt(0).dy);
    for (var i = 1; i < values.length; i++) {
      final a = pt(i - 1);
      final b = pt(i);
      final cx = (a.dx + b.dx) / 2;
      line.cubicTo(cx, a.dy, cx, b.dy, b.dx, b.dy);
    }
    final fill = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withOpacity(0.28), color.withOpacity(0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );

    final last = pt(values.length - 1);
    canvas.drawCircle(last, 7, Paint()..color = color.withOpacity(0.25));
    canvas.drawCircle(last, 4, Paint()..color = color);
    final label = '${values.last} $unit';
    final tw = label.length * 6.2 + 16;
    final tipRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(math.min(last.dx, size.width - tw / 2), last.dy - 17),
        width: tw,
        height: 20,
      ),
      const Radius.circular(8),
    );
    canvas.drawRRect(tipRect, Paint()..color = tip);
    _text(
      canvas,
      label,
      Offset(tipRect.center.dx, tipRect.top + 4),
      size: 10,
      color: dark ? C.night : Colors.white,
      centered: true,
    );
  }

  @override
  bool shouldRepaint(covariant _CurvePainter old) => old.values != values;
}


/// Effort (x) against marks (y). Top-left chapters are the best starting point.
class EffortScatter extends StatelessWidget {
  const EffortScatter({super.key, required this.points, this.height = 200});

  final List<EffortMarksPoint> points;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(painter: _ScatterPainter(points)),
      );
}

class _ScatterPainter extends CustomPainter {
  _ScatterPainter(this.points);

  final List<EffortMarksPoint> points;

  static const _colors = {
    Quadrant.doFirst: C.lime,
    Quadrant.bigRocks: C.coral,
    Quadrant.quickWins: C.teal,
    Quadrant.later: Colors.white38,
  };

  @override
  void paint(Canvas canvas, Size size) {
    final axis = Paint()
      ..color = Colors.white24
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, size.height - 14), Offset(size.width, size.height - 14), axis);
    canvas.drawLine(const Offset(14, 0), Offset(14, size.height), axis);
    if (points.isEmpty) return;
    final maxMarks = points.map((p) => p.marks).fold<double>(1, (a, b) => b > a ? b : a);
    final w = size.width - 34;
    final h = size.height - 30;
    // chapters with the same effort and marks are nudged apart
    final seen = <String, int>{};
    for (final p in points) {
      final k = '${p.effort}-${p.marks.toStringAsFixed(1)}';
      final n = seen[k] = (seen[k] ?? 0) + 1;
      final x = 24 + w * ((p.effort - 1) / 4) + (n - 1) * 6.0;
      final y = 6 + h * (1 - p.marks / maxMarks);
      canvas.drawCircle(Offset(x, y), 5, Paint()..color = _colors[p.quadrant]!);
    }
  }

  @override
  bool shouldRepaint(covariant _ScatterPainter old) => old.points != points;
}
