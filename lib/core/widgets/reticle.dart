import 'package:material_ui/material_ui.dart';

/// PAL's mark: the corners of a camera frame around a weight plate.
class PalMark extends StatelessWidget {
  const PalMark({
    super.key,
    required this.size,
    required this.corners,
    required this.plate,
  });

  final double size;
  final Color corners;
  final Color plate;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: MarkPainter(corners: corners, plate: plate),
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

/// The measures of the mark, in hundredths of its size. `tool/build_icons.dart`
/// makes the app icons from the same numbers.
abstract final class MarkShape {
  static const frame = 88.0;
  static const arm = 24.0;
  static const stroke = 7.0;
  static const radius = 12.0;

  /// The edges of the plate from outside to inside: a rim, a gap, a disc and
  /// the hole.
  static const plate = [29.0, 21.8, 19.2, 7.5];
}

class MarkPainter extends CustomPainter {
  const MarkPainter({required this.corners, required this.plate});

  final Color corners;
  final Color plate;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.shortestSide / 100;
    final middle = size.center(Offset.zero);
    paintCorners(
      canvas,
      Rect.fromCenter(
        center: middle,
        width: MarkShape.frame * unit,
        height: MarkShape.frame * unit,
      ),
      color: corners,
      length: MarkShape.arm * unit,
      width: MarkShape.stroke * unit,
      radius: MarkShape.radius * unit,
    );
    final rings = Path()..fillType = PathFillType.evenOdd;
    for (final edge in MarkShape.plate) {
      rings.addOval(Rect.fromCircle(center: middle, radius: edge * unit));
    }
    canvas.drawPath(rings, Paint()..color = plate);
  }

  @override
  bool shouldRepaint(MarkPainter old) =>
      old.corners != corners || old.plate != plate;
}
