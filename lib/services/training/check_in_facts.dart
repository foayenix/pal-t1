import '../../core/utils/format.dart';
import '../../models/library.dart';
import '../../models/muscle.dart';
import '../../models/plan.dart';
import '../../models/workout.dart';
import 'strength.dart';

/// What the training log says about the time between two photos.
class CheckInFacts {
  const CheckInFacts({
    required this.sessionsPlanned,
    required this.sessionsDone,
    required this.strength,
  });

  /// [workouts] is newest first. [bodyKg] is the person's weight, if known.
  factory CheckInFacts.from({
    required Plan plan,
    required List<Workout> workouts,
    required Library library,
    required DateTime from,
    required DateTime to,
    double? bodyKg,
  }) {
    final end = DateTime(to.year, to.month, to.day + 1);
    final start = DateTime(from.year, from.month, from.day);
    final period = [
      for (final workout in workouts)
        if (!workout.startedAt.isBefore(start) &&
            workout.startedAt.isBefore(end))
          workout,
    ];
    // Weeks before the first workout in PAL say nothing about the person.
    final first = workouts.isEmpty ? null : workouts.last.startedAt;
    final counted = first == null || first.isBefore(start) ? start : first;
    final weeks = first == null ? 0 : daysBetween(counted, end) / 7;

    final sessions = <String, List<ExerciseSession>>{};
    for (final workout in period) {
      for (final exercise in workout.exercises) {
        final sets = exercise.workingSets;
        if (sets.isEmpty) continue;
        sessions
            .putIfAbsent(exercise.exerciseId, () => [])
            .add(
              ExerciseSession(
                workoutId: workout.id,
                date: workout.startedAt,
                sets: sets,
              ),
            );
      }
    }
    final trends = <MuscleGroup, List<double>>{};
    for (final entry in sessions.entries) {
      final exercise = library.exercise(entry.key);
      if (exercise == null) continue;
      final trend = strengthTrend(exercise, entry.value, bodyKg: bodyKg);
      if (trend == null) continue;
      for (final group in exercise.primaryGroups) {
        trends.putIfAbsent(group, () => []).add(trend);
      }
    }
    return CheckInFacts(
      sessionsPlanned: (weeks * plan.days.length).round(),
      sessionsDone: period.length,
      strength: {
        for (final entry in trends.entries)
          entry.key: entry.value.reduce((a, b) => a + b) / entry.value.length,
      },
    );
  }

  final int sessionsPlanned;
  final int sessionsDone;

  /// Average strength change of each area's lifts, .05 being 5% stronger.
  final Map<MuscleGroup, double> strength;
}
