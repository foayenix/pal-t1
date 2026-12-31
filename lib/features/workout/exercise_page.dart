import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/exercise_text.dart';
import '../../core/utils/format.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/plate_bar.dart';
import '../../models/exercise.dart';
import '../../models/workout.dart';
import '../../providers/providers.dart';
import '../exercise/swap_sheet.dart';
import 'set_editing.dart';

/// One exercise of the running workout: what to aim for and its sets.
class ExercisePage extends ConsumerWidget {
  const ExercisePage({super.key, required this.workout, required this.logged});

  final Workout workout;
  final WorkoutExercise logged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exercise = ref.watch(libraryProvider).exercise(logged.exerciseId)!;
    final profile = ref.watch(profileProvider);
    final log = ref.read(activeWorkoutProvider.notifier);
    final change = changeOf(logged.target);
    final current = logged.nextSet;
    final barKg = current?.weightKg ?? logged.workingSets.lastOrNull?.weightKg;
    final top = logged.sets.where((set) => !set.warmup).firstOrNull;
    final warmUp = top?.weightKg == null || logged.sets.any((set) => set.warmup)
        ? const <({double? weightKg, int reps})>[]
        : ref.watch(trainerProvider).warmUp(exercise, top!.weightKg!);
    final canWarmUp =
        warmUp.isNotEmpty &&
        logged.workingSets.isEmpty &&
        exercise.compound &&
        exercise.measure == Measure.reps &&
        exercise.load != LoadType.assisted &&
        exercise.load != LoadType.bodyweight;
    final undone = logged.sets
        .where((set) => !set.done && !set.warmup)
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(pagePadding, 10, pagePadding, 24),
      children: [
        Semantics(
          header: true,
          child: Text(exercise.name, style: context.text.headlineMedium),
        ),
        const SizedBox(height: 4),
        Text(
          targetGoal(exercise, logged.target),
          style: context.text.titleSmall?.copyWith(color: context.pal.soft),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (change != null)
              Tag(
                change.text,
                icon: change.up ? Icons.arrow_upward : null,
                good: change.up,
              ),
            if (!exercise.isCardio)
              Tag(exercise.compound ? 'Compound' : 'Isolation'),
          ],
        ),
        const SizedBox(height: 12),
        Text(unbroken(logged.target.why), style: context.text.bodyMedium),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _Tool(
              icon: Icons.menu_book_outlined,
              label: 'How to',
              onTap: () => context.push('/exercise/${exercise.id}'),
            ),
            _Tool(
              icon: Icons.swap_horiz,
              label: 'Swap',
              // Finished sets belong to this exercise.
              onTap: logged.sets.any((set) => set.done)
                  ? () => showNote(
                      context,
                      'You already did sets here. Add another exercise from '
                      'the overview instead.',
                    )
                  : () => _swap(context, ref, exercise),
            ),
            _Tool(
              icon: Icons.photo_camera_outlined,
              label: 'Scan',
              onTap: () => context.push('/scan'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _SetTable(logged: logged, exercise: exercise, current: current),
        const SizedBox(height: 6),
        if (!exercise.isCardio)
          Wrap(
            spacing: 4,
            children: [
              TextButton.icon(
                onPressed: () => log.addSet(logged),
                icon: const Icon(Icons.add, size: 20),
                label: const Text('Add set'),
              ),
              if (logged.sets.length > 1 && undone.isNotEmpty)
                TextButton.icon(
                  onPressed: () => log.removeSet(undone.last),
                  icon: const Icon(Icons.remove, size: 20),
                  label: const Text('Remove set'),
                ),
              if (canWarmUp)
                TextButton.icon(
                  onPressed: () => log.addWarmup(logged, warmUp),
                  icon: const Icon(
                    Icons.local_fire_department_outlined,
                    size: 20,
                  ),
                  label: const Text('Add warm-up'),
                ),
            ],
          ),
        if (usesLongBar(exercise) && barKg != null) ...[
          const SizedBox(height: 14),
          PlateBar(weightKg: barKg, unit: profile.unit),
        ],
      ],
    );
  }

  Future<void> _swap(
    BuildContext context,
    WidgetRef ref,
    Exercise exercise,
  ) async {
    final choice = await showSwapSheet(
      context,
      exercise: exercise,
      exclude: {for (final e in workout.exercises) e.exerciseId},
      offerPlan: workout.planDayId != null,
    );
    if (choice == null) return;
    await ref
        .read(activeWorkoutProvider.notifier)
        .swap(logged, choice.exercise.id);
    if (choice.inPlan) {
      await swapInPlan(ref, workout.planDayId!, exercise, choice.exercise);
    }
  }
}

class _Tool extends StatelessWidget {
  const _Tool({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ElevatedButton.icon(
    onPressed: onTap,
    icon: Icon(icon, size: 20),
    label: Text(label),
    style: ElevatedButton.styleFrom(
      minimumSize: const Size(48, 44),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      textStyle: context.text.labelMedium,
    ),
  );
}

class _SetTable extends ConsumerWidget {
  const _SetTable({
    required this.logged,
    required this.exercise,
    required this.current,
  });

  final WorkoutExercise logged;
  final Exercise exercise;
  final LoggedSet? current;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unit = ref.watch(profileProvider.select((p) => p.unit));
    final word = measureWord(exercise.measure);
    final head = context.text.labelSmall;
    var count = 0;
    return OneByOne(
      child: Column(
        children: [
          // Every value below says what it is.
          ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.only(left: 12, bottom: 4),
              child: Row(
                children: [
                  SizedBox(width: 44, child: Text('Set', style: head)),
                  if (exercise.usesWeight)
                    Expanded(
                      child: Text(
                        exercise.load == LoadType.assisted
                            ? '${unit.label} of help'
                            : exercise.load == LoadType.bodyweight
                            ? '${unit.label} added'
                            : exercise.load == LoadType.dumbbell
                            ? '${unit.label} each'
                            : unit.label,
                        textAlign: TextAlign.center,
                        style: head,
                      ),
                    ),
                  Expanded(
                    child: Text(
                      '${word[0].toUpperCase()}${word.substring(1)}',
                      textAlign: TextAlign.center,
                      style: head,
                    ),
                  ),
                  const SizedBox(width: 56),
                ],
              ),
            ),
          ),
          for (final set in logged.sets)
            _SetRow(
              label: set.warmup ? 'W' : '${++count}',
              logged: logged,
              exercise: exercise,
              set: set,
              current: set.id == current?.id,
            ),
        ],
      ),
    );
  }
}

class _SetRow extends ConsumerWidget {
  const _SetRow({
    required this.label,
    required this.logged,
    required this.exercise,
    required this.set,
    required this.current,
  });

  final String label;
  final WorkoutExercise logged;
  final Exercise exercise;
  final LoggedSet set;
  final bool current;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.pal;
    final unit = ref.watch(profileProvider.select((p) => p.unit));
    final color = set.done ? c.ink : (current ? c.ink : c.soft);
    final style = context.text.headlineSmall?.copyWith(
      color: color,
      height: 1.1,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final missing = needsWeight(exercise, set);
    Widget cell(String text, String hint, VoidCallback onTap) => Expanded(
      child: Semantics(
        button: true,
        label: hint,
        excludeSemantics: true,
        onTap: onTap,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Center(child: Text(text, style: style)),
          ),
        ),
      ),
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.only(left: 12),
      decoration: BoxDecoration(
        color: current ? c.surface : null,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: current ? c.accent : c.background.withValues(alpha: 0),
          width: 2,
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 42,
            child: Text(
              label,
              semanticsLabel: set.warmup ? 'Warm-up' : 'Set $label',
              style: context.text.column.copyWith(color: c.soft),
            ),
          ),
          if (exercise.usesWeight)
            cell(
              missing
                  ? '?'
                  : set.weightKg == null
                  ? '0'
                  : weightNumber(set.weightKg!, unit),
              missing
                  ? 'Choose a weight'
                  : 'Weight ${weight(set.weightKg ?? 0, unit)}',
              () => editWeight(context, ref, logged, set),
            ),
          cell(
            '${set.reps}',
            '${set.reps} ${measureWord(exercise.measure)}',
            () => editReps(context, ref, logged, set),
          ),
          SizedBox(
            width: 54,
            height: 52,
            child: IconButton(
              tooltip: set.done ? 'Mark as not done' : 'Mark as done',
              onPressed: () async {
                if (missing) {
                  await editWeight(context, ref, logged, set);
                } else if (set.done) {
                  tapFeedback();
                  ref.read(restProvider.notifier).stop();
                  await ref
                      .read(activeWorkoutProvider.notifier)
                      .setDone(set, done: false);
                } else {
                  await finishSet(ref, logged, set);
                }
              },
              icon: Icon(
                set.done ? Icons.check_circle : Icons.circle_outlined,
                size: 30,
                color: set.done ? c.good : c.faint,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
