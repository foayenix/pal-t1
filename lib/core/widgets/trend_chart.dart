import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme/pal_theme.dart';
import '../utils/format.dart';

typedef TrendPoint = ({DateTime date, double value});

/// One value over time. Touch it to read a single day.
class TrendChart extends StatefulWidget {
  const TrendChart({
    super.key,
    required this.points,
    required this.format,
    required this.now,
    this.height = 190,
  });

  /// Oldest first, at least two.
  final List<TrendPoint> points;

  /// Writes a value with its unit, such as "62.5 kg".
  final String Function(double value) format;
  final DateTime now;
  final double height;

  @override
  State<TrendChart> createState() => _TrendChartState();
}

class _TrendChartState extends State<TrendChart> {
  int? _touched;

  void _touch(Offset position, double width) {
    final plot = _Plot(widget.points, Size(width, widget.height));
    var best = 0;
    for (var i = 1; i < widget.points.length; i++) {
      if ((plot.x(i) - position.dx).abs() <
          (plot.x(best) - position.dx).abs()) {
        best = i;
      }
    }
    if (best != _touched) setState(() => _touched = best);
  }

  @override
  Widget build(BuildContext context) {
    final points = widget.points;
    final first = points.first;
    final last = points.last;
    return Semantics(
      label:
          'From ${widget.format(first.value)} on '
          '${shortDate(first.date, now: widget.now)} to '
          '${widget.format(last.value)} on '
          '${shortDate(last.date, now: widget.now)}',
      image: true,
      child: LayoutBuilder(
        builder: (context, box) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (event) => _touch(event.localPosition, box.maxWidth),
          onHorizontalDragUpdate: (event) =>
              _touch(event.localPosition, box.maxWidth),
          onHorizontalDragEnd: (_) => setState(() => _touched = null),
          child: MouseRegion(
            onHover: (event) => _touch(event.localPosition, box.maxWidth),
            onExit: (_) => setState(() => _touched = null),
            child: CustomPaint(
              size: Size(box.maxWidth, widget.height),
              painter: _TrendPainter(
                points: points,
                touched: _touched,
                format: widget.format,
                now: widget.now,
                colors: context.pal,
                label: context.text.labelSmall!.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                value: context.text.labelMedium!,
                scaler: MediaQuery.textScalerOf(context),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Round numbers for the lines behind the chart.
List<double> niceTicks(double low, double high) {
  final span = max(high - low, high.abs() * .02 + .5);
  final rough = span / 2;
  final power = pow(10, (log(rough) / ln10).floor()).toDouble();
  final step = [
    1,
    2,
    2.5,
    5,
    10,
  ].map((part) => part * power).firstWhere((value) => value >= rough);
  final start = (low / step).floor() * step;
  final ticks = <double>[];
  for (var value = start.toDouble(); ; value += step) {
    ticks.add(value);
    if (value >= high) return ticks;
  }
}

class _Plot {
  _Plot(this.points, this.size)
    : ticks = niceTicks(
        points.map((p) => p.value).reduce(min),
        points.map((p) => p.value).reduce(max),
      );

  final List<TrendPoint> points;
  final Size size;
  final List<double> ticks;

  static const top = 30.0;
  static const bottom = 24.0;
  static const right = 46.0;
  static const inset = 6.0;

  double get plotRight => size.width - right;

  double x(int index) {
    final start = points.first.date.millisecondsSinceEpoch;
    final end = points.last.date.millisecondsSinceEpoch;
    if (end == start) return plotRight / 2;
    final part =
        (points[index].date.millisecondsSinceEpoch - start) / (end - start);
    return inset + (plotRight - 2 * inset) * part;
  }

  double y(double value) {
    final part = (value - ticks.first) / (ticks.last - ticks.first);
    return top + (size.height - top - bottom) * (1 - part);
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({
    required this.points,
    required this.touched,
    required this.format,
    required this.now,
    required this.colors,
    required this.label,
    required this.value,
    required this.scaler,
  });

  final List<TrendPoint> points;
  final int? touched;
  final String Function(double value) format;
  final DateTime now;
  final PalColors colors;
  final TextStyle label;
  final TextStyle value;
  final TextScaler scaler;

  TextPainter _text(String text, TextStyle style) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler.clamp(maxScaleFactor: 1.3),
    maxLines: 1,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final plot = _Plot(points, size);
    final grid = Paint()
      ..color = colors.line
      ..strokeWidth = 1;
    for (final tick in plot.ticks) {
      final y = plot.y(tick).roundToDouble() + .5;
      canvas.drawLine(Offset(0, y), Offset(plot.plotRight, y), grid);
      final text = _text(number(tick), label);
      text.paint(canvas, Offset(plot.plotRight + 8, y - text.height / 2));
    }

    final line = Path()..moveTo(plot.x(0), plot.y(points[0].value));
    for (var i = 1; i < points.length; i++) {
      line.lineTo(plot.x(i), plot.y(points[i].value));
    }
    final floor = plot.y(plot.ticks.first);
    final wash = Path.from(line)
      ..lineTo(plot.x(points.length - 1), floor)
      ..lineTo(plot.x(0), floor)
      ..close();
    canvas
      ..drawPath(wash, Paint()..color = colors.accent.withValues(alpha: .1))
      ..drawPath(
        line,
        Paint()
          ..color = colors.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );

    final bottom = size.height - _Plot.bottom + 7;
    _text(
      shortDate(points.first.date, now: now),
      label,
    ).paint(canvas, Offset(0, bottom));
    final end = _text(shortDate(points.last.date, now: now), label);
    end.paint(canvas, Offset(plot.plotRight - end.width, bottom));

    final index = touched ?? points.length - 1;
    final at = Offset(plot.x(index), plot.y(points[index].value));
    if (touched != null) {
      canvas.drawLine(
        Offset(at.dx, _Plot.top - 6),
        Offset(at.dx, floor),
        Paint()
          ..color = colors.faint
          ..strokeWidth = 1,
      );
    }
    canvas
      ..drawCircle(at, 7, Paint()..color = colors.background)
      ..drawCircle(at, 5, Paint()..color = colors.accent);

    final main = _text(format(points[index].value), value);
    final day = touched == null
        ? null
        : _text('  ${shortDate(points[index].date, now: now)}', label);
    final width = main.width + (day?.width ?? 0);
    final left = (at.dx - width / 2).clamp(0.0, plot.plotRight - width);
    final height = touched == null ? at.dy - 26 : 2.0;
    main.paint(canvas, Offset(left, max(2, height)));
    day?.paint(
      canvas,
      Offset(
        left + main.width,
        max(2, height) + (main.height - day.height) / 2,
      ),
    );
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      old.points != points ||
      old.touched != touched ||
      old.colors != colors ||
      old.scaler != scaler;
}
