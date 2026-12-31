import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../models/muscle.dart';
import '../theme/pal_theme.dart';
import '../utils/format.dart';

/// Weekly sets per muscle against the range that works for most people.
class SetsMeter extends StatelessWidget {
  const SetsMeter({
    super.key,
    required this.sets,
    required this.range,
    this.muscles = main,
  });

  /// The muscles people ask about. The smaller ones follow from these.
  static const main = [
    Muscle.chest,
    Muscle.lats,
    Muscle.upperBack,
    Muscle.sideDelts,
    Muscle.rearDelts,
    Muscle.biceps,
    Muscle.triceps,
    Muscle.quads,
    Muscle.hamstrings,
    Muscle.glutes,
    Muscle.calves,
    Muscle.abs,
  ];

  final Map<Muscle, double> sets;
  final (int, int) range;
  final List<Muscle> muscles;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final (low, high) = range;
    final top = max(
      high * 1.25,
      muscles.map((muscle) => sets[muscle] ?? 0).fold(0.0, max),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final muscle in muscles)
          Semantics(
            label: '${muscle.label}: ${number(sets[muscle] ?? 0)} sets a week',
            excludeSemantics: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    flex: 4,
                    child: Text(muscle.label, style: context.text.bodyMedium),
                  ),
                  Expanded(
                    flex: 7,
                    child: SizedBox(
                      height: 14,
                      child: CustomPaint(
                        painter: _MeterPainter(
                          value: (sets[muscle] ?? 0) / top,
                          from: low / top,
                          to: high / top,
                          colors: c,
                        ),
                      ),
                    ),
                  ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 42),
                    child: Text(
                      number(sets[muscle] ?? 0),
                      textAlign: TextAlign.right,
                      style: context.text.column,
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 22,
              height: 14,
              margin: const EdgeInsets.only(top: 3, right: 8),
              decoration: BoxDecoration(
                color: c.accentWash,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Expanded(
              child: Text(
                '$low to $high sets a week works well for most people at your '
                'level. A muscle that helps in an exercise counts for half.',
                style: context.text.bodySmall,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MeterPainter extends CustomPainter {
  _MeterPainter({
    required this.value,
    required this.from,
    required this.to,
    required this.colors,
  });

  final double value;
  final double from;
  final double to;
  final PalColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    RRect bar(double start, double end, double height, double radius) =>
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            start * size.width,
            (size.height - height) / 2,
            end * size.width,
            (size.height + height) / 2,
          ),
          Radius.circular(radius),
        );
    canvas
      ..drawRRect(bar(0, 1, 6, 3), Paint()..color = colors.control)
      ..drawRRect(
        bar(from, to, size.height, 4),
        Paint()..color = colors.accentWash,
      );
    if (value > 0) {
      canvas.drawRRect(
        bar(0, min(1, value), 6, 3),
        Paint()..color = colors.accent,
      );
    }
  }

  @override
  bool shouldRepaint(_MeterPainter old) =>
      old.value != value ||
      old.from != from ||
      old.to != to ||
      old.colors != colors;
}
