import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:stude_core/stude_core.dart';

/// Body colours per mood, from the pastel emotion sheet in the references.
const Map<DumpyMood, Color> dumpyColors = {
  DumpyMood.normal: Color(0xFFCFE6E3),
  DumpyMood.excited: Color(0xFFFFE27A),
  DumpyMood.focused: Color(0xFFA8D5B5),
  DumpyMood.happy: Color(0xFFF4B9BC),
  DumpyMood.proud: Color(0xFFF7C9A9),
  DumpyMood.surprised: Color(0xFFF9CBAE),
  DumpyMood.tired: Color(0xFFD9DAD7),
  DumpyMood.sleepy: Color(0xFFC5D8EC),
  DumpyMood.worried: Color(0xFFC7B4E8),
  DumpyMood.grumpy: Color(0xFFE06B7F),
  DumpyMood.sad: Color(0xFF8FAEE8),
  DumpyMood.stressed: Color(0xFFE59A94),
};

/// Dumpy, drawn in code. Each mood changes body shape, colour and face.
class Dumpy extends StatefulWidget {
  const Dumpy({
    super.key,
    required this.mood,
    this.size = 160,
    this.animate = true,
  });

  final DumpyMood mood;
  final double size;
  final bool animate;

  @override
  State<Dumpy> createState() => _DumpyState();
}

class _DumpyState extends State<Dumpy> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate) _c.repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = Curves.easeInOut.transform(_c.value);
        return Transform.translate(
          offset: Offset(0, -widget.size * 0.035 * t),
          child: CustomPaint(
            size: Size.square(widget.size),
            painter: _DumpyPainter(widget.mood, t),
          ),
        );
      },
    );
  }
}

class _DumpyPainter extends CustomPainter {
  _DumpyPainter(this.mood, this.t);

  final DumpyMood mood;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    const inkColor = Color(0xFF2B2623);
    final ink = Paint()
      ..color = inkColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.03
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = inkColor;

    Offset p(double x, double y) => Offset(s * x, s * y);
    void dot(double x, double y, [double r = 0.022]) =>
        canvas.drawCircle(p(x, y), s * r, fill);
    void line(double x1, double y1, double x2, double y2) =>
        canvas.drawLine(p(x1, y1), p(x2, y2), ink);
    void curve(double x1, double y1, double cx, double cy, double x2,
        double y2) {
      canvas.drawPath(
        Path()
          ..moveTo(s * x1, s * y1)
          ..quadraticBezierTo(s * cx, s * cy, s * x2, s * y2),
        ink,
      );
    }

    // '>' and '<' eyes
    void chevL(double x, double y) => canvas.drawPath(
          Path()
            ..moveTo(s * (x - 0.035), s * (y - 0.04))
            ..lineTo(s * (x + 0.025), s * y)
            ..lineTo(s * (x - 0.035), s * (y + 0.04)),
          ink,
        );
    void chevR(double x, double y) => canvas.drawPath(
          Path()
            ..moveTo(s * (x + 0.035), s * (y - 0.04))
            ..lineTo(s * (x - 0.025), s * y)
            ..lineTo(s * (x + 0.035), s * (y + 0.04)),
          ink,
        );
    void spiral(double cx, double cy) {
      final path = Path();
      for (var i = 0; i <= 40; i++) {
        final a = i / 40 * 2.2 * 2 * math.pi;
        final r = i / 40 * s * 0.05;
        final pt = Offset(s * cx + r * math.cos(a), s * cy + r * math.sin(a));
        if (i == 0) {
          path.moveTo(pt.dx, pt.dy);
        } else {
          path.lineTo(pt.dx, pt.dy);
        }
      }
      canvas.drawPath(path, ink..strokeWidth = s * 0.02);
      ink.strokeWidth = s * 0.03;
    }

    void cheeks() {
      final blush = Paint()..color = const Color(0xFFE9778B).withOpacity(0.35);
      canvas.drawCircle(p(0.25, 0.58), s * 0.045, blush);
      canvas.drawCircle(p(0.75, 0.58), s * 0.045, blush);
    }

    // shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(s * 0.5, s * 0.9),
        width: s * 0.6 * (1 - 0.08 * t),
        height: s * 0.07,
      ),
      Paint()..color = Colors.black.withOpacity(0.08),
    );

    // body
    var body = Path()
      ..addRRect(RRect.fromRectAndRadius(
        Rect.fromLTWH(s * 0.12, s * 0.22, s * 0.76, s * 0.6),
        Radius.circular(s * 0.3),
      ));
    Path union(Path a, Path b) => Path.combine(PathOperation.union, a, b);
    Path circle(double x, double y, double r) =>
        Path()..addOval(Rect.fromCircle(center: p(x, y), radius: s * r));

    switch (mood) {
      case DumpyMood.focused: // ghost-like scalloped bottom
        for (var i = 0; i < 3; i++) {
          body = union(body, circle(0.27 + 0.23 * i, 0.8, 0.105));
        }
      case DumpyMood.grumpy: // tulip crown
        for (final x in [0.27, 0.5, 0.73]) {
          body = union(
            body,
            Path()
              ..moveTo(s * (x - 0.1), s * 0.27)
              ..lineTo(s * x, s * 0.08)
              ..lineTo(s * (x + 0.1), s * 0.27)
              ..close(),
          );
        }
      case DumpyMood.stressed: // little ears
        body = union(body, circle(0.2, 0.25, 0.1));
        body = union(body, circle(0.8, 0.25, 0.1));
      case DumpyMood.happy: // heart-ish top
        body = union(body, circle(0.36, 0.25, 0.17));
        body = union(body, circle(0.64, 0.25, 0.17));
      case DumpyMood.surprised: // jelly bottom
        for (final x in [0.22, 0.41, 0.59, 0.78]) {
          body = union(body, circle(x, 0.82, 0.075));
        }
      default:
        break;
    }
    canvas.drawPath(body, Paint()..color = dumpyColors[mood]!);

    // face
    switch (mood) {
      case DumpyMood.normal:
        dot(0.36, 0.5);
        dot(0.64, 0.5);
        line(0.46, 0.6, 0.54, 0.6);
      case DumpyMood.excited:
        chevL(0.36, 0.5);
        chevR(0.64, 0.5);
        curve(0.43, 0.58, 0.5, 0.67, 0.57, 0.58);
      case DumpyMood.focused:
        curve(0.3, 0.5, 0.36, 0.57, 0.42, 0.5);
        curve(0.58, 0.5, 0.64, 0.57, 0.7, 0.5);
        curve(0.45, 0.6, 0.5, 0.64, 0.55, 0.6);
      case DumpyMood.happy:
        chevL(0.36, 0.5);
        chevR(0.64, 0.5);
        curve(0.42, 0.58, 0.5, 0.7, 0.58, 0.58);
        cheeks();
      case DumpyMood.proud:
        curve(0.3, 0.52, 0.36, 0.43, 0.42, 0.52);
        curve(0.58, 0.52, 0.64, 0.43, 0.7, 0.52);
        curve(0.4, 0.58, 0.5, 0.7, 0.6, 0.58);
        cheeks();
      case DumpyMood.surprised:
        dot(0.36, 0.47, 0.026);
        dot(0.64, 0.47, 0.026);
        canvas.drawOval(
          Rect.fromCenter(center: p(0.5, 0.61), width: s * 0.07, height: s * 0.09),
          ink,
        );
      case DumpyMood.tired:
        line(0.3, 0.5, 0.42, 0.52);
        line(0.58, 0.52, 0.7, 0.5);
        line(0.45, 0.62, 0.55, 0.62);
      case DumpyMood.sleepy:
        line(0.3, 0.52, 0.42, 0.52);
        line(0.58, 0.52, 0.7, 0.52);
        canvas.drawCircle(p(0.5, 0.62), s * 0.022, ink);
      case DumpyMood.worried:
        dot(0.36, 0.5);
        dot(0.64, 0.5);
        line(0.28, 0.41, 0.42, 0.36);
        line(0.58, 0.36, 0.72, 0.41);
        curve(0.43, 0.63, 0.5, 0.58, 0.57, 0.63);
      case DumpyMood.grumpy:
        dot(0.36, 0.52);
        dot(0.64, 0.52);
        line(0.28, 0.4, 0.43, 0.45);
        line(0.57, 0.45, 0.72, 0.4);
        curve(0.42, 0.65, 0.5, 0.58, 0.58, 0.65);
      case DumpyMood.sad:
        dot(0.36, 0.5);
        dot(0.64, 0.5);
        final tear = Paint()..color = const Color(0xFFEAF2FF);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(s * 0.345, s * 0.54, s * 0.03, s * 0.1),
            Radius.circular(s * 0.015),
          ),
          tear,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(s * 0.625, s * 0.54, s * 0.03, s * 0.1),
            Radius.circular(s * 0.015),
          ),
          tear,
        );
        curve(0.43, 0.66, 0.5, 0.6, 0.57, 0.66);
      case DumpyMood.stressed:
        spiral(0.36, 0.5);
        spiral(0.64, 0.5);
        canvas.drawPath(
          Path()
            ..moveTo(s * 0.4, s * 0.64)
            ..lineTo(s * 0.45, s * 0.6)
            ..lineTo(s * 0.5, s * 0.64)
            ..lineTo(s * 0.55, s * 0.6)
            ..lineTo(s * 0.6, s * 0.64),
          ink,
        );
    }
  }

  @override
  bool shouldRepaint(covariant _DumpyPainter old) =>
      old.mood != mood || old.t != t;
}
