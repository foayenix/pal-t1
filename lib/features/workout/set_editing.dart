import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/format.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/number_sheet.dart';
import '../../models/exercise.dart';
import '../../models/workout.dart';
import '../../providers/providers.dart';
import '../../services/training/plates.dart';

/// True when a set cannot be logged before a weight is chosen.
bool needsWeight(Exercise exercise, LoggedSet set) =>
    exercise.usesWeight &&
    !exercise.load.weightOptional &&
    set.weightKg == null;

/// True for lifts on the long bar, whose plates PAL can work out.
bool usesLongBar(Exercise exercise) =>
    exercise.load == LoadType.barbell && exercise.usesEquipment('barbell');

/// Marks [set] as done and starts the rest, if there is a set to rest for.
Future<void> finishSet(
  WidgetRef ref,
  WorkoutExercise logged,
  LoggedSet set,
) async {
  tapFeedback();
  final log = ref.read(activeWorkoutProvider.notifier);
  final timer = ref.read(restProvider.notifier);
  final exercise = ref.read(libraryProvider).exercise(logged.exerciseId)!;
  final rests =
      ref.read(profileProvider).restTimer &&
      !set.warmup &&
      !exercise.isCardio &&
      ref
          .read(activeWorkoutProvider)
          .value!
          .exercises
          .expand((exercise) => exercise.sets)
          .any((other) => !other.done && other.id != set.id);
  await log.setDone(set, done: true);
  if (rests) timer.start(logged.target.rest);
}

/// Asks for the weight of [set] and saves it. The sets after it follow.
Future<void> editWeight(
  BuildContext context,
  WidgetRef ref,
  WorkoutExercise logged,
  LoggedSet set,
) async {
  final exercise = ref.read(libraryProvider).exercise(logged.exerciseId)!;
  final profile = ref.read(profileProvider);
  final unit = profile.unit;
  final step = profile.stepFor(exercise.load);
  final kg = set.weightKg ?? logged.target.weightKg;
  final start = kg != null
      ? unit.fromKg(kg)
      : exercise.load.weightOptional
      ? 0.0
      : usesLongBar(exercise)
      ? standardBar(unit)
      : step * 2;
  final value = await showNumberSheet(
    context,
    title: set.warmup ? 'Warm-up weight' : 'Weight',
    value: start,
    step: step,
    unit: '${unit.label} ${exercise.load.hint}'.trim(),
    note: switch (exercise.load) {
      LoadType.barbell when usesLongBar(exercise) =>
        'Count the bar too. A long bar weighs '
            '${number(standardBar(unit))} ${unit.label}.',
      LoadType.barbell => 'Count the bar too, if you know what it weighs.',
      LoadType.dumbbell => 'The weight of one dumbbell.',
      LoadType.plates => 'Count the plates, not the machine.',
      LoadType.assisted => 'The help the machine gives. Less is harder.',
      LoadType.bodyweight => 'Added on top of your own weight. 0 for none.',
      _ => null,
    },
  );
  if (value == null) return;
  await ref
      .read(activeWorkoutProvider.notifier)
      .changeWeight(
        logged,
        set,
        value == 0 && exercise.load.weightOptional ? null : unit.toKg(value),
      );
}

/// Asks for the reps, seconds or minutes of [set] and saves them.
Future<void> editReps(
  BuildContext context,
  WidgetRef ref,
  WorkoutExercise logged,
  LoggedSet set,
) async {
  final exercise = ref.read(libraryProvider).exercise(logged.exerciseId)!;
  final word = measureWord(exercise.measure);
  final value = await showNumberSheet(
    context,
    title: '${word[0].toUpperCase()}${word.substring(1)}',
    value: set.reps.toDouble(),
    step: exercise.measure == Measure.seconds ? 5 : 1,
    unit: exercise.unilateral ? '$word each side' : word,
    decimals: false,
    max: 999,
  );
  if (value == null) return;
  await ref.read(activeWorkoutProvider.notifier).changeReps(set, value.round());
}
