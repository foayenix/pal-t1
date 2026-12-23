import 'dart:convert';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../models/muscle.dart';
import '../../models/profile.dart';
import '../theme/pal_theme.dart';

class _Part {
  const _Part(this.path, this.muscle, this.hair);

  final Path path;
  final Muscle? muscle;
  final bool hair;
}

class _View {
  const _View(this.size, this.parts);

  final Size size;
  final List<_Part> parts;
}

/// The body drawings from assets/data/body_map.json.
class BodyDrawings {
  BodyDrawings._(this._views);

  factory BodyDrawings.parse(String text) {
    final json = jsonDecode(text) as Map<String, dynamic>;
    _View view(Map<String, dynamic> data) => _View(
          Size((data['w'] as num).toDouble(), (data['h'] as num).toDouble()),
          [
            for (final part in data['parts'] as List)
              _Part(
                parsePath((part as Map)['d'] as String),
                Muscle.byId(part['m'] as String),
                part['m'] == 'hair',
              ),
          ],
        );
    return BodyDrawings._({
      for (final figure in BodyFigure.values)
        figure: (
          view((json[figure.name] as Map)['front'] as Map<String, dynamic>),
          view((json[figure.name] as Map)['back'] as Map<String, dynamic>),
        ),
    });
  }

  final Map<BodyFigure, (_View, _View)> _views;

  _View _of(BodyFigure figure, {required bool back}) =>
      back ? _views[figure]!.$2 : _views[figure]!.$1;

  /// The outline of the whole body, scaled to [size].
  Path outline(BodyFigure figure, Size size, {required bool back}) {
    final view = _of(figure, back: back);
    final scale = min(
      size.width / view.size.width,
      size.height / view.size.height,
    );
    final move = Matrix4.identity()
      ..translateByDouble(
        (size.width - view.size.width * scale) / 2,
        (size.height - view.size.height * scale) / 2,
        0,
        1,
      )
      ..scaleByDouble(scale, scale, 1, 1);
    final all = Path();
    for (final part in view.parts) {
      all.addPath(part.path, Offset.zero);
    }
    return all.transform(move.storage);
  }

  /// Reads the small part of SVG paths the file uses: absolute M, L, C and Z.
  static Path parsePath(String data) {
    final path = Path();
    for (final match in RegExp('([MLCZ])([^MLCZ]*)').allMatches(data)) {
      final n = [
        for (final word in match[2]!.trim().split(RegExp(r'\s+')))
          if (word.isNotEmpty) double.parse(word),
      ];
      switch (match[1]) {
        case 'M':
          path.moveTo(n[0], n[1]);
        case 'L':
          for (var i = 0; i + 1 < n.length; i += 2) {
            path.lineTo(n[i], n[i + 1]);
          }
        case 'C':
          for (var i = 0; i + 5 < n.length; i += 6) {
            path.cubicTo(n[i], n[i + 1], n[i + 2], n[i + 3], n[i + 4], n[i + 5]);
          }
        case 'Z':
          path.close();
      }
    }
    return path;
  }
}

/// Makes the drawings available to every [BodyMap] below it.
class BodyDrawingsScope extends InheritedWidget {
  const BodyDrawingsScope({
    super.key,
    required this.drawings,
    required super.child,
  });

  final BodyDrawings drawings;

  static BodyDrawings of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BodyDrawingsScope>()!.drawings;

  @override
  bool updateShouldNotify(BodyDrawingsScope old) => drawings != old.drawings;
}

/// Front and back of the body, with the trained muscles coloured.
class BodyMap extends StatelessWidget {
  const BodyMap({
    super.key,
    required this.levels,
    required this.figure,
    required this.height,
    required this.label,
  });

  /// How strongly each muscle is coloured, from 0 to 1.
  final Map<Muscle, double> levels;
  final BodyFigure figure;
  final double height;

  /// What the map shows, for screen readers.
  final String label;

  /// Main muscles in full colour, helping ones lighter.
  static Map<Muscle, double> forMuscles(
    Iterable<Muscle> primary,
    Iterable<Muscle> secondary,
  ) =>
      {
        for (final muscle in secondary) muscle: .4,
        for (final muscle in primary) muscle: 1,
      };

  @override
  Widget build(BuildContext context) => Semantics(
        label: label,
        image: true,
        child: ExcludeSemantics(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final back in [false, true])
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: height * .05),
                  child: _BodyView(
                    view: BodyDrawingsScope.of(context)._of(figure, back: back),
                    levels: levels,
                    height: height,
                  ),
                ),
            ],
          ),
        ),
      );
}

class _BodyView extends StatelessWidget {
  const _BodyView({
    required this.view,
    required this.levels,
    required this.height,
  });

  final _View view;
  final Map<Muscle, double> levels;
  final double height;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size(view.size.width * height / view.size.height, height),
        painter: _BodyPainter(view, levels, context.pal),
      );
}

class _BodyPainter extends CustomPainter {
  _BodyPainter(this.view, this.levels, this.colors);

  final _View view;
  final Map<Muscle, double> levels;
  final PalColors colors;

  double _level(Muscle muscle) {
    final own = levels[muscle] ?? 0;
    // The outer hips have no part of their own in the drawing.
    return muscle == Muscle.glutes
        ? max(own, levels[Muscle.abductors] ?? 0)
        : own;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / view.size.width, size.height / view.size.height);
    final paint = Paint()..isAntiAlias = true;
    for (final part in view.parts) {
      final muscle = part.muscle;
      paint.color = part.hair
          ? colors.bodyHair
          : muscle == null
              ? colors.body
              : Color.lerp(
                  colors.bodyMuscle,
                  colors.accent,
                  _level(muscle).clamp(0, 1).toDouble(),
                )!;
      canvas.drawPath(part.path, paint);
    }
  }

  @override
  bool shouldRepaint(_BodyPainter old) =>
      old.view != view || old.levels != levels || old.colors != colors;
}
