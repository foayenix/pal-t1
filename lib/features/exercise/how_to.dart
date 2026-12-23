import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/widgets/common.dart';
import '../../models/exercise.dart';
import 'exercise_pictures.dart';

/// Numbered steps.
class Steps extends StatelessWidget {
  const Steps(this.steps, {super.key});

  final List<String> steps;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (i, step) in steps.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: MergeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 28,
                  child: Text(
                    '${i + 1}',
                    style: context.text.column.copyWith(
                      color: context.pal.accentText,
                      height: 1.2,
                    ),
                  ),
                ),
                Expanded(child: Text(step, style: context.text.bodyMedium)),
              ],
            ),
          ),
        ),
    ],
  );
}

/// Drawings, steps, where to feel it and what goes wrong most.
class HowTo extends StatelessWidget {
  const HowTo(this.exercise, {super.key, this.top = 32});

  final Exercise exercise;
  final double top;

  @override
  Widget build(BuildContext context) => OneByOne(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle('How to do it', top: top),
        if (exercise.pictures > 0) ...[
          ExercisePictures(exercise),
          const SizedBox(height: 16),
        ],
        Steps(exercise.steps),
        const SectionTitle('Where you should feel it', top: 16),
        Text(exercise.feel, style: context.text.bodyMedium),
        const SectionTitle('What often goes wrong', top: 24),
        for (final mistake in exercise.mistakes)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 28,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Icon(
                        Icons.close,
                        size: 18,
                        color: context.pal.danger,
                      ),
                    ),
                  ),
                ),
                Expanded(child: Text(mistake, style: context.text.bodyMedium)),
              ],
            ),
          ),
      ],
    ),
  );
}
