import 'package:material_ui/material_ui.dart';

class DraftLineLogoMark extends StatelessWidget {
  const DraftLineLogoMark({super.key, this.size = 34});
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(width: size, height: size, child: CustomPaint(painter: _DraftLineLogoPainter()));
  }
}

class _DraftLineLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final bgRect = RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, h), Radius.circular(w * 0.22));
    canvas.drawRRect(bgRect, Paint()..color = const Color(0xFF09090B));

    final white = Paint()..color = const Color(0xFFFAFAFA);
    final crimson = Paint()..color = const Color(0xFFDC2626);
    final barH = h * 0.115;
    final r = Radius.circular(barH * 0.35);

    // Top scene heading rule
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.22, h * 0.26, w * 0.56, barH), r), white);
    // Middle indented dialogue rule + crimson active cursor block
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.34, h * 0.445, w * 0.31, barH), r), white);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.70, h * 0.445, w * 0.08, barH), r), crimson);
    // Bottom action line rule
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.22, h * 0.63, w * 0.44, barH), r), white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
