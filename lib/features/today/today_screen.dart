import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/exercise_text.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/body_map.dart';
import '../../core/widgets/common.dart';
import '../../models/muscle.dart';
import '../../models/plan.dart';
import '../../models/workout.dart';
import '../../providers/providers.dart';
import '../../services/training/plan_builder.dart';
import '../../services/training/schedule.dart';
import '../../services/training/volume.dart';
import '../exercise/exercise_row.dart';
import 'week_strip.dart';

/// Photos show little when they are taken more often than this.
const photoEveryDays = 28;

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(planProvider).value;
    final next = ref.watch(nextUpProvider).value;
    final active = ref.watch(activeWorkoutProvider).value;
    if (plan == null || next == null) {
      return const Scaffold(body: SizedBox.shrink());
    }
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                    pagePadding, 18, pagePadding, 24),
                children: [
                  _Heading(next: next, active: active),
                  const SizedBox(height: 22),
                  _Week(plan: plan),
                  const SizedBox(height: 12),
                  if (active == null) ...[
                    _DayExercises(day: next.day),
                    const _PhotoReminder(),
                  ] else
                    _OpenWorkout(workout: active),
                ],
              ),
            ),
            _StartBar(next: next, active: active),
          ],
        ),
      ),
    );
  }
}

class _Heading extends ConsumerWidget {
  const _Heading({required this.next, required this.active});

  final NextUp next;
  final Workout? active;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(libraryProvider);
    final figure = ref.watch(profileProvider.select((p) => p.figure));
    final today = ref.watch(todayProvider);
    final running = active;
    final items = next.day.items;
    final ids = running == null
        ? items.map((item) => item.exerciseId)
        : running.exercises.map((exercise) => exercise.exerciseId);
    final sets = running == null
        ? plannedSets(items, library)
        : <Muscle, double>{
            for (final id in ids)
              for (final muscle
                  in library.exercise(id)?.primary ?? const <Muscle>[])
                muscle: 3,
          };
    final when = running != null
        ? 'Workout in progress'
        : switch (next.inDays) {
            0 => 'Today, ${shortDate(today, now: today)}',
            1 => 'Tomorrow',
            _ => weekdayName(
                DateTime(today.year, today.month, today.day + next.inDays)
                    .weekday),
          };
    final minutes = (PlanBuilder.secondsFor(items, library) / 300).round() * 5;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                when,
                style: context.text.titleSmall?.copyWith(
                  color: running == null && next.inDays > 0
                      ? context.pal.soft
                      : context.pal.accentText,
                ),
              ),
              const SizedBox(height: 4),
              Semantics(
                header: true,
                child: Text(
                  running?.name ?? next.day.name,
                  style: context.text.headlineLarge,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                running == null
                    ? '${plural(items.length, 'exercise')}, about $minutes min'
                    : '${plural(running.setsDone, 'set')} done',
                style: context.text.bodySmall,
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        BodyMap(
          height: 128,
          figure: figure,
          label: 'Trains ${muscleText(sets.keys.where((m) => sets[m]! >= 2))}',
          levels: {
            for (final entry in sets.entries)
              entry.key: entry.value >= 3 ? 1 : (entry.value >= 1.5 ? .4 : 0),
          },
        ),
      ],
    );
  }
}

class _Week extends ConsumerWidget {
  const _Week({required this.plan});

  final Plan plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(historyProvider).value ?? const [];
    return WeekStrip(
      plan: plan,
      today: ref.watch(todayProvider),
      doneOn: {for (final workout in history) dayOf(workout.startedAt)},
    );
  }
}

class _DayExercises extends ConsumerWidget {
  const _DayExercises({required this.day});

  final PlanDay day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(libraryProvider);
    final unit = ref.watch(profileProvider.select((p) => p.unit));
    final targets = ref.watch(dayTargetsProvider(day.id)).value;
    if (day.items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: EmptyNote(
          title: 'This day has no exercises yet',
          text: 'Add some, and PAL works out the sets, reps and weight.',
          action: ElevatedButton(
            onPressed: () => context.push('/plan/day/${day.id}'),
            child: const Text('Add exercises'),
          ),
        ),
      );
    }
    return Column(
      children: [
        for (final (i, item) in day.items.indexed) ...[
          if (i > 0) const Divider(),
          if (library.exercise(item.exerciseId) case final exercise?)
            ExerciseRow(
              number: i + 1,
              exercise: exercise,
              goal: targets == null || i >= targets.length
                  ? itemGoal(exercise, item)
                  : targetGoal(exercise, targets[i]),
              target: targets == null || i >= targets.length ? null : targets[i],
              unit: unit,
              onTap: () => context.push('/exercise/${exercise.id}'),
            ),
        ],
      ],
    );
  }
}

class _OpenWorkout extends ConsumerWidget {
  const _OpenWorkout({required this.workout});

  final Workout workout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(libraryProvider);
    final c = context.pal;
    return Column(
      children: [
        for (final (i, exercise) in workout.exercises.indexed) ...[
          if (i > 0) const Divider(),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              children: [
                Icon(
                  exercise.finished
                      ? Icons.check_circle
                      : Icons.circle_outlined,
                  color: exercise.finished ? c.good : c.faint,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    library.exercise(exercise.exerciseId)?.name ?? '',
                    style: context.text.titleMedium,
                  ),
                ),
                Text(
                  '${exercise.workingSets.length} of '
                  '${exercise.sets.where((set) => !set.warmup).length}',
                  style: context.text.column,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Asks for new photos at the start and then every four weeks.
class _PhotoReminder extends ConsumerWidget {
  const _PhotoReminder();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photos = ref.watch(photosProvider).value;
    final wanted = ref.watch(profileProvider.select((p) => p.photoReminder));
    final today = ref.watch(todayProvider);
    if (photos == null || !wanted) return const SizedBox.shrink();
    final first = photos.isEmpty;
    final age = first ? 0 : daysBetween(photos.first.takenAt, today);
    if (!first && age < photoEveryDays) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              first ? 'Take your first photos' : 'Time for new photos',
              style: context.text.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              first
                  ? 'You cannot take a "before" photo later. They stay on this '
                      'phone.'
                  : 'Your last ones are ${span(age)} old. Use the same spot and '
                      'the same light.',
              style: context.text.bodySmall,
            ),
            const SizedBox(height: 6),
            Wrap(
              children: [
                TextButton(
                  onPressed: () => context.push('/progress/camera'),
                  style: TextButton.styleFrom(
                    foregroundColor: context.pal.accentText,
                    padding: const EdgeInsets.only(right: 16),
                  ),
                  child: const Text('Take photos'),
                ),
                TextButton(
                  onPressed: () => ref
                      .read(profileProvider.notifier)
                      .change((p) => p.copyWith(photoReminder: false)),
                  style: TextButton.styleFrom(
                    foregroundColor: context.pal.soft,
                  ),
                  child: const Text('Stop asking'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StartBar extends ConsumerWidget {
  const _StartBar({required this.next, required this.active});

  final NextUp next;
  final Workout? active;

  @override
  Widget build(BuildContext context, WidgetRef ref) => DecoratedBox(
        decoration: BoxDecoration(
          color: context.pal.background,
          border: Border(top: BorderSide(color: context.pal.line)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(pagePadding, 12, 8, 12),
          child: Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: active != null
                      ? () => context.push('/workout')
                      : next.day.items.isEmpty
                          ? null
                          : () => startDay(context, ref, next.day),
                  child: Text(
                    active != null
                        ? 'Continue'
                        : next.inDays == 0
                            ? 'Start workout'
                            : 'Start it today',
                  ),
                ),
              ),
              if (active == null)
                IconButton(
                  tooltip: 'Choose another workout',
                  icon: const Icon(Icons.swap_vert),
                  onPressed: () => _chooseOther(context, ref),
                )
              else
                const SizedBox(width: pagePadding - 8),
            ],
          ),
        ),
      );

  Future<void> _chooseOther(BuildContext context, WidgetRef ref) async {
    final plan = ref.read(planProvider).value!;
    final day = await showPalSheet<PlanDay?>(
      context,
      title: 'Choose another workout',
      builder: (context) => Column(
        children: [
          for (final day in plan.days)
            if (day.items.isNotEmpty)
              ChoiceRow(
                title: day.name,
                detail: '${weekdayName(day.weekday)}, '
                    '${plural(day.items.length, 'exercise')}',
                selected: day.id == next.day.id,
                onTap: () => Navigator.pop(context, day),
              ),
          ChoiceRow(
            title: 'Open workout',
            detail: 'Add exercises as you go',
            selected: false,
            onTap: () => Navigator.pop(context, _open),
          ),
        ],
      ),
    );
    if (day == null || !context.mounted) return;
    if (identical(day, _open)) {
      await ref.read(activeWorkoutProvider.notifier).startOpen();
      if (context.mounted) await context.push('/workout');
    } else {
      await startDay(context, ref, day);
    }
  }

  static const _open =
      PlanDay(id: '', weekday: 1, groups: [], items: []);
}

/// Starts the workout of [day] and opens it.
Future<void> startDay(BuildContext context, WidgetRef ref, PlanDay day) async {
  await ref.read(activeWorkoutProvider.notifier).start(day);
  if (context.mounted) await context.push('/workout');
}
