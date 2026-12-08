import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

class DraftLineLogoMark extends StatelessWidget {
  const DraftLineLogoMark({super.key, this.size = 34});
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _DraftLineLogoPainter()),
    );
  }
}

class _DraftLineLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final bgPaint = Paint()..color = const Color(0xFF1E2022);
    final whitePaint = Paint()..color = const Color(0xFFFAFAFA);
    final goldPaint = Paint()..color = const Color(0xFFDFA92B);

    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, h), Radius.circular(w * 0.22)),
      bgPaint,
    );

    double sx(double u) => (u / 108.0) * w;
    double sy(double v) => (v / 108.0) * h;

    // Left white stem & top bracket
    final stem = Path()
      ..moveTo(sx(33), sy(25))
      ..lineTo(sx(48), sy(25))
      ..lineTo(sx(44.2), sy(32))
      ..lineTo(sx(40.5), sy(32))
      ..lineTo(sx(40.5), sy(60.5))
      ..lineTo(sx(33), sy(60.5))
      ..close();
    canvas.drawPath(stem, whitePaint);

    // Center gold fountain pen nib with breather hole
    final nib = Path()
      ..fillType = PathFillType.evenOdd
      ..moveTo(sx(53), sy(25))
      ..lineTo(sx(61.2), sy(44))
      ..lineTo(sx(58.2), sy(54.5))
      ..lineTo(sx(47.8), sy(54.5))
      ..lineTo(sx(44.8), sy(44))
      ..close()
      ..addOval(
        Rect.fromCircle(
          center: Offset(sx(53), sy(43)),
          radius: math.max(1.0, (2.1 / 108.0) * math.min(w, h)),
        ),
      );
    canvas.drawPath(nib, goldPaint);

    canvas.drawLine(
      Offset(sx(53), sy(25)),
      Offset(sx(53), sy(42.5)),
      Paint()
        ..color = const Color(0xFF1E2022)
        ..strokeWidth = math.max(1.0, (1.5 / 108.0) * math.min(w, h)),
    );

    // Nib collar
    canvas.drawRect(
      Rect.fromLTRB(sx(47.8), sy(56.7), sx(58.2), sy(60.5)),
      goldPaint,
    );

    // Right gold D bowl
    final bowl = Path()
      ..moveTo(sx(56.2), sy(25))
      ..cubicTo(sx(69.5), sy(25), sx(76.2), sy(33.5), sx(76.2), sy(44.5))
      ..cubicTo(sx(76.2), sy(52.2), sx(71.8), sy(57.8), sx(64.5), sy(60.5))
      ..lineTo(sx(60.8), sy(60.5))
      ..lineTo(sx(60.8), sy(54.5))
      ..lineTo(sx(63.8), sy(44))
      ..lineTo(sx(56.2), sy(26.8))
      ..close();
    canvas.drawPath(bowl, goldPaint);

    // Three stacked white page curves
    final curves = [
      (39.5, 63.2, 56.0, 76.8, 44.2, 73.2, 59.5, 67.0),
      (36.2, 69.5, 56.0, 77.8, 49.8, 74.2, 65.5, 73.3),
      (32.9, 75.8, 56.0, 78.8, 55.5, 75.0, 71.5, 79.6),
    ];
    for (final c in curves) {
      final (u0, yTop, uMid, uTip, yTip, uTail, yTail, yBot) = c;
      final p = Path()
        ..moveTo(sx(u0), sy(yTop))
        ..lineTo(sx(uMid), sy(yTop))
        ..cubicTo(sx(uMid + 8.5), sy(yTop), sx(uTip - 5.0), sy(yTop - 5.7), sx(uTip), sy(yTip))
        ..cubicTo(sx(uTail), sy(yTail), sx(uMid + 9.5), sy(yBot), sx(uMid), sy(yBot))
        ..lineTo(sx(u0), sy(yBot))
        ..close();
      canvas.drawPath(p, whitePaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
