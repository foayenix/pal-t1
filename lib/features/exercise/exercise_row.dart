import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/exercise_text.dart';
import '../../core/widgets/common.dart';
import '../../models/exercise.dart';
import '../../models/profile.dart';
import '../../models/workout.dart';

/// One exercise of a day with today's goal and what changed.
class ExerciseRow extends StatelessWidget {
  const ExerciseRow({
    super.key,
    required this.number,
    required this.exercise,
    required this.goal,
    required this.unit,
    this.target,
    this.onTap,
  });

  final int number;
  final Exercise exercise;
  final String goal;
  final WeightUnit unit;

  /// Null while it is still being worked out.
  final Target? target;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final change = target == null ? null : changeOf(target!);
    final load = loadText(exercise, target?.weightKg, unit);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 28,
              child: Text(
                '$number',
                style: context.text.column.copyWith(
                  color: c.soft,
                  height: 1.15,
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(exercise.name, style: context.text.titleMedium),
                  const SizedBox(height: 2),
                  Text(
                    exercise.compound ? '$goal • Compound' : goal,
                    style: context.text.bodySmall,
                  ),
                  if (change != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 7),
                      child: Tag(
                        change.text,
                        icon: change.up ? Icons.arrow_upward : null,
                        good: change.up,
                      ),
                    ),
                ],
              ),
            ),
            if (load != null)
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Text(
                  load,
                  style: context.text.headlineSmall?.copyWith(height: 1),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
