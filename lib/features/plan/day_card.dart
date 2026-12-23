import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../models/plan.dart';
import '../../providers/providers.dart';
import '../../services/training/plan_builder.dart';

/// Minutes a day takes, rounded to five.
int dayMinutes(PlanDay day, WidgetRef ref) =>
    (PlanBuilder.secondsFor(day.items, ref.read(libraryProvider)) / 300)
        .round() *
    5;

/// One day of the plan with its exercises.
class DayCard extends ConsumerWidget {
  const DayCard({super.key, required this.day, this.onTap, this.tag});

  final PlanDay day;
  final VoidCallback? onTap;
  final String? tag;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(libraryProvider);
    final c = context.pal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Panel(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        weekdayName(day.weekday),
                        style: context.text.labelMedium?.copyWith(
                          color: c.accentText,
                        ),
                      ),
                      if (tag != null) Tag(tag!),
                    ],
                  ),
                ),
                if (day.items.isNotEmpty)
                  Text(
                    '${dayMinutes(day, ref)} min',
                    style: context.text.bodySmall,
                  ),
                if (onTap != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 2),
                    child: Icon(Icons.chevron_right, color: c.faint),
                  ),
              ],
            ),
            Text(day.name, style: context.text.headlineSmall),
            const SizedBox(height: 8),
            if (day.items.isEmpty)
              Text('No exercises yet', style: context.text.bodySmall),
            for (final item in day.items)
              if (library.exercise(item.exerciseId) case final exercise?)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          exercise.name,
                          style: context.text.bodyMedium,
                        ),
                      ),
                      Text(
                        exercise.isCardio
                            ? '${range(item.repMin, item.repMax)} min'
                            : '${item.sets} × '
                                  '${range(item.repMin, item.repMax)}',
                        style: context.text.bodySmall,
                      ),
                    ],
                  ),
                ),
            if (day.focus != null) ...[
              const SizedBox(height: 8),
              Text(day.focus!, style: context.text.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}
