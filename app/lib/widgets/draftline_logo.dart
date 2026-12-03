import 'package:material_ui/material_ui.dart';

class DraftLineLogoMark extends StatelessWidget {
  const DraftLineLogoMark({super.key, this.size = 34});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _DraftLineLogoPainter(),
        child: Center(
          child: Padding(
            padding: EdgeInsets.only(left: size * 0.03),
            child: Text(
              'INT.',
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontFamily: 'CourierPrime',
                fontWeight: FontWeight.w700,
                fontSize: size * 0.34,
                height: 1.0,
                letterSpacing: -0.4,
                color: const Color(0xFFE7CE8A),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DraftLineLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = (w * 0.048).clamp(1.2, 2.2);
    final inset = stroke / 2;
    final radius = Radius.circular(w * 0.22);

    final bgRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(inset, inset, w - stroke, h - stroke),
      radius,
    );

    final bgPaint = Paint()
      ..color = const Color(0xFF18181B)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(bgRect, bgPaint);

    final borderPaint = Paint()
      ..color = const Color(0xFFD4A843)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawRRect(bgRect, borderPaint);

    // Three clean filmstrip sprocket slots along top and bottom margins
    final holePaint = Paint()
      ..color = const Color(0xFFD4A843).withValues(alpha: 0.85)
      ..style = PaintingStyle.fill;

    final holeW = w * 0.13;
    final holeH = h * 0.062;
    final holeRadius = Radius.circular(holeH * 0.35);
    final topY = h * 0.13;
    final botY = h * 0.87 - holeH;
    const centers = [0.26, 0.50, 0.74];

    for (final cx in centers) {
      final left = w * cx - holeW / 2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, topY, holeW, holeH),
          holeRadius,
        ),
        holePaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, botY, holeW, holeH),
          holeRadius,
        ),
        holePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
