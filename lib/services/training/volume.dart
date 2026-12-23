import '../../core/utils/format.dart';
import '../../models/exercise.dart';
import '../../models/library.dart';
import '../../models/muscle.dart';
import '../../models/plan.dart';
import '../../models/profile.dart';
import '../../models/workout.dart';
import 'plan_builder.dart';

/// Sets per muscle. A muscle that only helps in an exercise gets half a set,
/// which is the count that predicts growth best in current research.
typedef MuscleSets = Map<Muscle, double>;

/// The weekly sets most people grow well on, by experience: the start of the
/// useful range and the point where more adds little.
(int, int) weeklyRange(Experience experience) => switch (experience) {
  Experience.beginner => (8, 14),
  Experience.regular => (10, 18),
  Experience.experienced => (10, 20),
};

MuscleSets _count(Iterable<(String, int)> setsPerExercise, Library library) {
  final total = <Muscle, double>{};
  for (final (id, sets) in setsPerExercise) {
    final exercise = library.exercise(id);
    if (exercise == null || exercise.isCardio) continue;
    for (final muscle in exercise.muscles) {
      total[muscle] = (total[muscle] ?? 0) + exercise.creditFor(muscle) * sets;
    }
  }
  return total;
}

MuscleSets plannedSets(Iterable<PlanItem> items, Library library) =>
    _count(items.map((item) => (item.exerciseId, item.sets)), library);

MuscleSets weeklyPlanSets(Plan plan, Library library) =>
    plannedSets(plan.days.expand((day) => day.items), library);

/// The sets that were done, without warm-ups.
MuscleSets loggedSets(Iterable<WorkoutExercise> exercises, Library library) =>
    _count(
      exercises.map((logged) => (logged.exerciseId, logged.workingSets.length)),
      library,
    );

/// The sets a workout has, done or still to do, without warm-ups.
MuscleSets workoutSets(Iterable<WorkoutExercise> exercises, Library library) =>
    _count(
      exercises.map(
        (logged) =>
            (logged.exerciseId, logged.sets.where((set) => !set.warmup).length),
      ),
      library,
    );

/// Everything that was lifted, in kg: weight times reps, with both dumbbells
/// and both sides counted.
double liftedKg(Workout workout, Library library) {
  var total = 0.0;
  for (final logged in workout.exercises) {
    final exercise = library.exercise(logged.exerciseId);
    if (exercise == null ||
        exercise.measure != Measure.reps ||
        exercise.load == LoadType.assisted) {
      continue;
    }
    final times =
        (exercise.load == LoadType.dumbbell ? 2 : 1) *
        (exercise.unilateral ? 2 : 1);
    for (final set in logged.workingSets) {
      total += (set.weightKg ?? 0) * set.reps * times;
    }
  }
  return total;
}

/// Two days in a row that both train the same muscles directly.
class Overlap {
  const Overlap(this.first, this.second, this.muscles);

  final PlanDay first;
  final PlanDay second;
  final List<Muscle> muscles;

  String get text =>
      '${weekdayName(first.weekday)} and '
      '${weekdayName(second.weekday)} both train '
      '${joinWords(muscles.map((m) => m.label.toLowerCase()))}. '
      'Those muscles get one night of rest in between.';
}

List<Overlap> findOverlaps(Plan plan, Library library) {
  Map<Muscle, int> direct(PlanDay day) {
    final sets = <Muscle, int>{};
    for (final item in day.items) {
      final exercise = library.exercise(item.exerciseId);
      for (final muscle in exercise?.primary ?? const <Muscle>[]) {
        // Core recovers fast and supports every day anyway.
        if (muscle.group == MuscleGroup.core) continue;
        sets[muscle] = (sets[muscle] ?? 0) + item.sets;
      }
    }
    return sets;
  }

  final result = <Overlap>[];
  for (final first in plan.days) {
    for (final second in plan.days) {
      if (first.id == second.id || !isNextDay(first.weekday, second.weekday)) {
        continue;
      }
      final a = direct(first);
      final b = direct(second);
      final shared = [
        for (final muscle in a.keys)
          if (a[muscle]! >= 3 &&
              (b[muscle] ?? 0) >= 3 &&
              a[muscle]! + b[muscle]! >= 8)
            muscle,
      ];
      if (shared.isNotEmpty) result.add(Overlap(first, second, shared));
    }
  }
  return result;
}

/// Areas no day trains, not counting core and glutes, which other lifts cover.
List<MuscleGroup> missingGroups(Plan plan, Library library) {
  final sets = weeklyPlanSets(plan, library);
  return [
    for (final group in MuscleGroup.values)
      if (group.muscles.every((muscle) => (sets[muscle] ?? 0) < 2)) group,
  ];
}
