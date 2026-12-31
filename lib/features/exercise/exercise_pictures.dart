import 'package:material_ui/material_ui.dart';

import '../../models/exercise.dart';

/// Where the movement starts and where it goes, side by side. A single drawing
/// stands in the middle of the same space.
class ExercisePictures extends StatelessWidget {
  const ExercisePictures(this.exercise, {super.key});

  final Exercise exercise;

  /// The background that tool/build_exercise_pictures.py gives the drawings.
  static const _tile = Color(0xFFE7E9ED);

  /// Takes the glare out of them on a dark screen.
  static const _dim = ColorFilter.mode(Color(0xFFC4C8CE), BlendMode.modulate);

  @override
  Widget build(BuildContext context) {
    final two = exercise.pictures > 1;
    Widget picture(int number) => Image.asset(
      'assets/exercises/${exercise.id}_$number.webp',
      excludeFromSemantics: true,
    );
    final drawings = ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: two
          ? Row(
              spacing: 3,
              children: [
                for (final number in const [1, 2])
                  Expanded(
                    child: ColoredBox(
                      color: _tile,
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: picture(number),
                      ),
                    ),
                  ),
              ],
            )
          : ColoredBox(
              color: _tile,
              child: AspectRatio(
                aspectRatio: 2,
                child: Center(child: picture(1)),
              ),
            ),
    );
    return Semantics(
      image: true,
      label: two
          ? 'Two drawings: the start and the end of the movement'
          : 'A drawing of the exercise',
      child: Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          // Keeps the steps on the screen when it is a wide one.
          constraints: const BoxConstraints(maxWidth: 520),
          child: Theme.of(context).brightness == Brightness.dark
              ? ColorFiltered(colorFilter: _dim, child: drawings)
              : drawings,
        ),
      ),
    );
  }
}
