import 'package:material_ui/material_ui.dart';

/// PAL's mark: the corners of a camera frame around a weight plate.
class PalMark extends StatelessWidget {
  const PalMark({
    super.key,
    this.size = 96,
    required this.corners,
    required this.plate,
    required this.hole,
  });

  final double size;
  final Color corners;
  final Color plate;
  final Color hole;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: MarkPainter(corners: corners, plate: plate, hole: hole),
      );
}

/// Four corners of a square frame.
void paintCorners(
  Canvas canvas,
  Rect rect, {
  required Color color,
  required double length,
  required double width,
  double radius = 0,
}) {
  final paint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final r = Radius.circular(radius);
  final path = Path()
    ..moveTo(rect.left, rect.top + length)
    ..lineTo(rect.left, rect.top + radius)
    ..arcToPoint(Offset(rect.left + radius, rect.top), radius: r)
    ..lineTo(rect.left + length, rect.top)
    ..moveTo(rect.right - length, rect.top)
    ..lineTo(rect.right - radius, rect.top)
    ..arcToPoint(Offset(rect.right, rect.top + radius), radius: r)
    ..lineTo(rect.right, rect.top + length)
    ..moveTo(rect.right, rect.bottom - length)
    ..lineTo(rect.right, rect.bottom - radius)
    ..arcToPoint(Offset(rect.right - radius, rect.bottom), radius: r)
    ..lineTo(rect.right - length, rect.bottom)
    ..moveTo(rect.left + length, rect.bottom)
    ..lineTo(rect.left + radius, rect.bottom)
    ..arcToPoint(Offset(rect.left, rect.bottom - radius), radius: r)
    ..lineTo(rect.left, rect.bottom - length);
  canvas.drawPath(path, paint);
}

class MarkPainter extends CustomPainter {
  const MarkPainter({
    required this.corners,
    required this.plate,
    required this.hole,
  });

  final Color corners;
  final Color plate;
  final Color hole;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.shortestSide / 100;
    final middle = size.center(Offset.zero);
    paintCorners(
      canvas,
      Rect.fromCenter(center: middle, width: 88 * unit, height: 88 * unit),
      color: corners,
      length: 24 * unit,
      width: 7 * unit,
      radius: 12 * unit,
    );
    canvas
      ..drawCircle(middle, 29 * unit, Paint()..color = plate)
      ..drawCircle(
        middle,
        20.5 * unit,
        Paint()
          ..color = hole
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6 * unit,
      )
      ..drawCircle(middle, 7.5 * unit, Paint()..color = hole);
  }

  @override
  bool shouldRepaint(MarkPainter old) =>
      old.corners != corners || old.plate != plate || old.hole != hole;
}
