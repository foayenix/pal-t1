import 'package:material_ui/material_ui.dart';

import '../../models/profile.dart';
import '../../services/training/plates.dart';
import '../theme/pal_theme.dart';
import '../utils/format.dart';

/// Shows how to load a barbell: the plates for one side, in the colours that
/// competition plates have.
class PlateBar extends StatelessWidget {
  const PlateBar({super.key, required this.weightKg, required this.unit});

  final double weightKg;
  final WeightUnit unit;

  @override
  Widget build(BuildContext context) {
    final load = platesFor(unit.fromKg(weightKg), unit);
    final bar = '${number(standardBar(unit))} ${unit.label}';
    if (load == null) {
      return Text(
        'A standard bar weighs $bar. Take a lighter bar or dumbbells.',
        style: context.text.bodySmall,
      );
    }
    final names = [for (final plate in load.perSide) number(plate, digits: 2)];
    final text = names.isEmpty
        ? 'Just the $bar bar'
        : 'Per side: ${names.join(' + ')}, on a $bar bar';
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 76,
            width: double.infinity,
            child: CustomPaint(
              painter: _PlatePainter(load.perSide, unit, context.pal),
            ),
          ),
          const SizedBox(height: 6),
          Text(text, style: context.text.bodySmall),
          if (load.short > 0)
            Text(
              '${number(load.short, digits: 2)} ${unit.label} short with '
              'normal plates.',
              style: context.text.bodySmall,
            ),
        ],
      ),
    );
  }
}

/// Fill, edge and size of a plate. Size is a part of the largest plate.
(Color, Color, double, double) _look(double plate, WeightUnit unit) {
  const red = (Color(0xFFD6322C), Color(0xFF8E1A17));
  const blue = (Color(0xFF2A62C9), Color(0xFF173C82));
  const yellow = (Color(0xFFF0B90B), Color(0xFF94700A));
  const green = (Color(0xFF1E9A5D), Color(0xFF0F5E37));
  const white = (Color(0xFFF1F2F4), Color(0xFF9AA2AE));
  const steel = (Color(0xFF9AA2AE), Color(0xFF636B77));
  final ((fill, edge), size, width) = unit == WeightUnit.kg
      ? switch (plate) {
          25 => (red, 1.0, 17.0),
          20 => (blue, 1.0, 15.0),
          15 => (yellow, .88, 13.0),
          10 => (green, .72, 12.0),
          5 => (white, .52, 10.0),
          2.5 => (red, .42, 8.0),
          _ => (steel, .34, 7.0),
        }
      : switch (plate) {
          45 => (blue, 1.0, 16.0),
          35 => (yellow, .88, 14.0),
          25 => (green, .72, 12.0),
          10 => (white, .52, 10.0),
          5 => (steel, .42, 8.0),
          _ => (steel, .34, 7.0),
        };
  return (fill, edge, size, width);
}

class _PlatePainter extends CustomPainter {
  _PlatePainter(this.plates, this.unit, this.colors);

  final List<double> plates;
  final WeightUnit unit;
  final PalColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.height / 2;
    final steel = Paint()..color = colors.faint;
    RRect box(double x, double width, double height, double radius) =>
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, middle - height / 2, width, height),
          Radius.circular(radius),
        );

    const collar = 74.0;
    // The shaft, the collar and the sleeve that takes the plates.
    canvas
      ..drawRRect(box(0, collar, 7, 2), steel)
      ..drawRRect(box(collar, 8, 24, 2), steel);
    var x = collar + 11;
    final edges = [
      for (final plate in plates) _look(plate, unit),
    ];
    final used = edges.fold(0.0, (sum, look) => sum + look.$4 + 2);
    // Very heavy loads: draw the plates a little thinner.
    final room = size.width - x - 34;
    final squeeze = used > room ? room / used : 1.0;
    final sleeve = (used * squeeze + 34).clamp(110.0, size.width - x);
    canvas.drawRRect(
      box(collar + 8, sleeve, 13, 2),
      Paint()..color = colors.faint.withValues(alpha: .65),
    );
    for (final (fill, edge, part, width) in edges) {
      final plate = box(x, width * squeeze, size.height * part, 3);
      canvas
        ..drawRRect(plate, Paint()..color = fill)
        ..drawRRect(
          plate.deflate(.5),
          Paint()
            ..color = edge
            ..style = PaintingStyle.stroke,
        );
      x += (width + 2) * squeeze;
    }
  }

  @override
  bool shouldRepaint(_PlatePainter old) =>
      old.plates != plates || old.unit != unit || old.colors != colors;
}
