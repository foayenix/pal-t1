import 'dart:math';

import '../../models/exercise.dart';
import '../../models/workout.dart';

/// The weight someone could probably lift once, from a set of up to 12 reps
/// (Epley's formula). Longer sets say too little about strength to use.
double? estimatedMax(double weightKg, int reps) {
  if (weightKg <= 0 || reps < 1 || reps > 12) return null;
  return reps == 1 ? weightKg : weightKg * (1 + reps / 30);
}

/// The best estimate from one session, or null when no set qualifies.
double? sessionMax(Iterable<LoggedSet> sets) {
  double? best;
  for (final set in sets) {
    final value = estimatedMax(set.weightKg ?? 0, set.reps);
    if (value != null && value > (best ?? 0)) best = value;
  }
  return best;
}

enum RecordKind { weight, strength, reps }

/// Something the person did for the first time.
class PersonalRecord {
  const PersonalRecord(this.exerciseId, this.kind, this.set, this.previous);

  final String exerciseId;
  final RecordKind kind;
  final LoggedSet set;

  /// The old best: kg for weight and strength, reps for reps.
  final double previous;
}

/// Finds the best new record in [sets] compared with every [earlier] session.
///
/// A first session sets the baseline, so it never counts as a record.
PersonalRecord? newRecord({
  required Exercise exercise,
  required List<LoggedSet> sets,
  required List<ExerciseSession> earlier,
}) {
  final before = earlier.expand((session) => session.sets).toList();
  if (before.isEmpty || sets.isEmpty || exercise.isCardio) return null;
  if (exercise.load == LoadType.assisted) return null;

  double heaviest(List<LoggedSet> all) =>
      all.fold(0, (best, set) => max(best, set.weightKg ?? 0));
  final oldWeight = heaviest(before);
  if (oldWeight > 0 && heaviest(sets) > oldWeight + .01) {
    final top = sets.reduce(
        (a, b) => (b.weightKg ?? 0) > (a.weightKg ?? 0) ? b : a);
    return PersonalRecord(exercise.id, RecordKind.weight, top, oldWeight);
  }

  final oldMax = sessionMax(before);
  if (oldMax != null) {
    for (final set in sets) {
      final value = estimatedMax(set.weightKg ?? 0, set.reps);
      if (value != null && value > oldMax * 1.005 && value == sessionMax(sets)) {
        return PersonalRecord(exercise.id, RecordKind.strength, set, oldMax);
      }
    }
    return null;
  }

  if (oldWeight == 0) {
    final oldReps = before.map((set) => set.reps).reduce(max);
    final top = sets.reduce((a, b) => b.reps > a.reps ? b : a);
    if (top.reps > oldReps) {
      return PersonalRecord(
          exercise.id, RecordKind.reps, top, oldReps.toDouble());
    }
  }
  return null;
}

/// How much a lift changed from its first to its last weeks in [sessions]
/// (newest first), as a part of the start. Null with too little to compare.
///
/// Uses the best of the two sessions at each end, so one bad day does not
/// decide it.
double? strengthTrend(List<ExerciseSession> sessions) {
  final values = [
    for (final session in sessions.reversed) ?sessionMax(session.sets),
  ];
  if (values.length < 4) return null;
  final start = max(values[0], values[1]);
  final end = max(values[values.length - 1], values[values.length - 2]);
  return end / start - 1;
}
