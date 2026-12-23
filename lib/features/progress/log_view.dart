import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/body_map.dart';
import '../../core/widgets/common.dart';
import '../../models/workout.dart';
import '../../providers/providers.dart';
import '../../services/training/volume.dart';

/// The last seven days at a glance and every workout before that.
class LogView extends ConsumerWidget {
  const LogView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(historyProvider).value;
    if (history == null) return const SizedBox.shrink();
    if (history.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(pagePadding, 6, pagePadding, 36),
        children: const [
          EmptyNote(
            title: 'No workouts yet',
            text: 'Each workout you finish ends up here, with every set.',
          ),
        ],
      );
    }
    final today = ref.watch(todayProvider);
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(pagePadding, 6, pagePadding, 36),
      itemCount: history.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) return _LastWeek(history: history);
        final workout = history[i - 1];
        final date = workout.startedAt;
        final newMonth = i == 1 ||
            history[i - 2].startedAt.month != date.month ||
            history[i - 2].startedAt.year != date.year;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (newMonth)
              SectionTitle(
                '${monthName(date.month)}'
                '${date.year == today.year ? '' : ' ${date.year}'}',
                top: 26,
              )
            else
              const Divider(),
            _WorkoutRow(workout: workout),
          ],
        );
      },
    );
  }
}

class _LastWeek extends ConsumerWidget {
  const _LastWeek({required this.history});

  final List<Workout> history;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(libraryProvider);
    final profile = ref.watch(profileProvider);
    final today = ref.watch(todayProvider);
    final recent = [
      for (final workout in history)
        if (daysBetween(workout.startedAt, today) < 7) workout,
    ];
    final sets = loggedSets(
        [for (final workout in recent) ...workout.exercises], library);
    final (low, _) = weeklyRange(profile.experience);
    final count = recent.fold(0, (sum, workout) => sum + workout.setsDone);
    return Panel(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Last 7 days', style: context.text.titleMedium),
                const SizedBox(height: 6),
                Text(
                  recent.isEmpty
                      ? 'No workouts'
                      : '${plural(recent.length, 'workout')}\n'
                          '${plural(count, 'set')}',
                  style: context.text.headlineSmall,
                ),
                const SizedBox(height: 6),
                Text(
                  'The fuller the colour, the closer a muscle is to $low sets.',
                  style: context.text.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          BodyMap(
            height: 150,
            figure: profile.figure,
            label: 'What you trained in the last 7 days',
            levels: {
              for (final entry in sets.entries)
                entry.key: (entry.value / low).clamp(0, 1).toDouble(),
            },
          ),
        ],
      ),
    );
  }
}

class _WorkoutRow extends StatelessWidget {
  const _WorkoutRow({required this.workout});

  final Workout workout;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () => context.push('/history/${workout.id}'),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              SizedBox(
                width: 54,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${workout.startedAt.day}',
                        style: context.text.headlineSmall),
                    Text(weekdayShort(workout.startedAt.weekday),
                        style: context.text.labelSmall),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(workout.name, style: context.text.titleMedium),
                    Text(
                      '${plural(workout.setsDone, 'set')}, '
                      '${duration(workout.duration)}',
                      style: context.text.bodySmall,
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: context.pal.faint),
            ],
          ),
        ),
      );
}
