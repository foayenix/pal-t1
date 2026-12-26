import '../../models/exercise.dart';
import '../../models/profile.dart';
import '../../models/workout.dart';
import 'workout_file.dart';

/// A workout from before PAL, ready for the log.
class PastWorkout {
  const PastWorkout({
    required this.name,
    required this.startedAt,
    required this.finishedAt,
    required this.exercises,
  });

  final String name;
  final DateTime startedAt;
  final DateTime finishedAt;
  final List<(String exerciseId, List<PastSet> sets)> exercises;

  int get sets => exercises.fold(0, (total, entry) => total + entry.$2.length);
}

typedef PastSet = ({double? weightKg, int reps, bool warmup});

/// Turns [log] into workouts for PAL's log. [match] says which exercise each
/// name stands for. Names without one are left out, and so are workouts of
/// which nothing remains.
///
/// [unit] counts where the file does not say. With [bothDumbbells] the weights
/// were written down for two dumbbells together. PAL counts one.
List<PastWorkout> pastWorkouts(
  OldLog log, {
  required Map<String, Exercise?> match,
  required WeightUnit unit,
  bool bothDumbbells = false,
}) => [
  for (final workout in log.workouts)
    if (_exercises(workout, match, unit, bothDumbbells) case final exercises
        when exercises.isNotEmpty)
      PastWorkout(
        name: workout.name,
        startedAt: workout.startedAt,
        finishedAt: workout.finishedAt,
        exercises: [
          for (final entry in exercises.entries) (entry.key, entry.value),
        ],
      ),
];

Map<String, List<PastSet>> _exercises(
  OldWorkout workout,
  Map<String, Exercise?> match,
  WeightUnit unit,
  bool bothDumbbells,
) {
  final result = <String, List<PastSet>>{};
  for (final old in workout.exercises) {
    final exercise = match[old.name];
    if (exercise == null) continue;
    final sets = [
      for (final set in old.sets) ?_set(set, exercise, unit, bothDumbbells),
    ];
    // Two names can stand for one exercise.
    if (sets.isNotEmpty) result.putIfAbsent(exercise.id, () => []).addAll(sets);
  }
  return result;
}

PastSet? _set(
  OldSet set,
  Exercise exercise,
  WeightUnit unit,
  bool bothDumbbells,
) {
  final seconds = set.seconds ?? 0;
  final count = switch (exercise.measure) {
    Measure.reps => set.reps ?? 0,
    Measure.seconds => seconds.round(),
    Measure.minutes => seconds <= 0 ? 0 : (seconds / 60).ceil(),
  };
  if (count < 1 || count > 3600) return null;
  var kg = (set.unit ?? unit).toKg(set.weight ?? 0);
  // Some apps write help on a machine as a weight below zero.
  if (exercise.load == LoadType.assisted) kg = kg.abs();
  if (bothDumbbells && exercise.load == LoadType.dumbbell) kg /= 2;
  if (kg > 1000) return null;
  return (
    weightKg: exercise.usesWeight && kg > 0 ? kg : null,
    reps: count,
    warmup: set.warmup,
  );
}

/// What the log keeps as the goal of a workout that PAL did not plan.
Target pastTarget(List<PastSet> sets, GymApp app) {
  final work = sets.where((set) => !set.warmup).toList();
  final reps = [for (final set in work.isEmpty ? sets : work) set.reps]..sort();
  return Target(
    sets: work.length,
    repMin: reps.first,
    repMax: reps.last,
    aim: reps.first,
    rest: 120,
    reason: TargetReason.custom,
    why: 'From ${app.label}.',
  );
}
