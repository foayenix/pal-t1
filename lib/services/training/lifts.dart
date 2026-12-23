import '../../models/exercise.dart';
import '../../models/library.dart';
import '../../models/workout.dart';
import 'strength.dart';

/// How one exercise went over time.
class LiftProgress {
  const LiftProgress({
    required this.exercise,
    required this.sessions,
    required this.values,
    required this.estimated,
    required this.change,
  });

  final Exercise exercise;

  /// Newest first.
  final List<ExerciseSession> sessions;

  /// One value per session, oldest first: the estimated max in kg, or else the
  /// most reps, seconds or minutes in a set.
  final List<double> values;

  /// Whether [values] are estimated maxes.
  final bool estimated;

  /// Change since the start, .05 being 5% stronger. Null without estimates or
  /// with too little to compare.
  final double? change;

  /// The set that counts in the latest session.
  LoggedSet get best => sessions.first.sets.reduce((a, b) {
    final difference =
        movedKg(exercise, b) * (1 + b.reps / 30) -
        movedKg(exercise, a) * (1 + a.reps / 30);
    return difference > 0 || (difference == 0 && b.reps > a.reps) ? b : a;
  });
}

/// Every exercise in [workouts] (newest first), the last one done first.
/// [bodyKg] is the person's weight, if known.
List<LiftProgress> liftProgress(
  List<Workout> workouts,
  Library library, {
  double? bodyKg,
}) {
  final sessions = <String, List<ExerciseSession>>{};
  for (final workout in workouts) {
    for (final logged in workout.exercises) {
      final sets = logged.workingSets;
      if (sets.isEmpty) continue;
      sessions
          .putIfAbsent(logged.exerciseId, () => [])
          .add(
            ExerciseSession(
              workoutId: workout.id,
              date: workout.startedAt,
              sets: sets,
            ),
          );
    }
  }
  return [
    for (final entry in sessions.entries)
      if (library.exercise(entry.key) case final exercise?)
        progressOf(exercise, entry.value, bodyKg: bodyKg),
  ];
}

/// [sessions] is newest first and not empty.
LiftProgress progressOf(
  Exercise exercise,
  List<ExerciseSession> sessions, {
  double? bodyKg,
}) {
  final oldestFirst = sessions.reversed.toList();
  // An exercise with nothing but the body gets measured in reps until someone
  // adds weight. From then on only an estimate can compare the two.
  final loaded =
      exercise.load != LoadType.bodyweight ||
      sessions.any(
        (session) => session.sets.any((set) => (set.weightKg ?? 0) > 0),
      );
  final maxes = [
    if (loaded)
      for (final session in oldestFirst)
        ?sessionMax(exercise, session.sets, bodyKg: bodyKg),
  ];
  return LiftProgress(
    exercise: exercise,
    sessions: sessions,
    estimated: maxes.isNotEmpty,
    values: maxes.isNotEmpty
        ? maxes
        : [
            for (final session in oldestFirst)
              session.sets
                  .fold(0, (int best, set) => set.reps > best ? set.reps : best)
                  .toDouble(),
          ],
    change: maxes.isEmpty
        ? null
        : strengthTrend(exercise, sessions, bodyKg: bodyKg),
  );
}
