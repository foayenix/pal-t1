import 'dart:math';

import '../../models/exercise.dart';
import '../../models/workout.dart';

/// The weight someone could probably lift once, from a set of up to 12 reps
/// (Epley's formula). Longer sets say too little about strength to use.
double? estimatedMax(double weightKg, int reps) {
  if (weightKg <= 0 || reps < 1 || reps > 12) return null;
  return reps == 1 ? weightKg : weightKg * (1 + reps / 30);
}

/// Counted for the body where someone has not entered their own weight.
const typicalBodyKg = 75.0;

/// The weight that moves in one rep. In a pull-up that is the person and what
/// they add, on an assisted machine the person without the help.
double movedKg(Exercise exercise, LoggedSet set, {double? bodyKg}) {
  final weight = set.weightKg ?? 0;
  final body = bodyKg ?? typicalBodyKg;
  return switch (exercise.load) {
    LoadType.bodyweight => body + weight,
    LoadType.assisted => max(0, body - weight),
    _ => weight,
  };
}

/// The best estimated max from one session, counted like [movedKg], or null
/// when no set qualifies.
double? sessionMax(
  Exercise exercise,
  Iterable<LoggedSet> sets, {
  double? bodyKg,
}) {
  if (exercise.measure != Measure.reps) return null;
  double? best;
  for (final set in sets) {
    final value = estimatedMax(
      movedKg(exercise, set, bodyKg: bodyKg),
      set.reps,
    );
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

  double kg(LoggedSet set) => set.weightKg ?? 0;
  final heaviest = sets.reduce(
    (a, b) => kg(b) > kg(a) || (kg(b) == kg(a) && b.reps > a.reps) ? b : a,
  );
  final oldWeight = before.map(kg).reduce(max);
  final bodyweight = exercise.load == LoadType.bodyweight;
  if ((oldWeight > 0 || bodyweight) && kg(heaviest) > oldWeight + .01) {
    return PersonalRecord(exercise.id, RecordKind.weight, heaviest, oldWeight);
  }

  // Without weight, or with the body as most of it, more reps are the record.
  if (oldWeight == 0 || bodyweight) {
    PersonalRecord? best;
    for (final set in sets) {
      final most = before
          .where((old) => kg(old) >= kg(set))
          .map((old) => old.reps)
          .fold(0, max);
      if (set.reps > most && (best == null || kg(set) > kg(best.set))) {
        best = PersonalRecord(
          exercise.id,
          RecordKind.reps,
          set,
          most.toDouble(),
        );
      }
    }
    return best;
  }

  final oldMax = sessionMax(exercise, before);
  final newMax = sessionMax(exercise, sets);
  if (oldMax == null || newMax == null || newMax <= oldMax * 1.005) return null;
  return PersonalRecord(
    exercise.id,
    RecordKind.strength,
    sets.firstWhere((set) => estimatedMax(kg(set), set.reps) == newMax),
    oldMax,
  );
}

/// How much a lift changed from its first to its last weeks in [sessions]
/// (newest first), as a part of the start. Null with too little to compare.
///
/// Takes the best of the first two sessions and of up to four at the end. So
/// one bad day does not decide it, and neither do the lighter sessions that PAL
/// asks for when someone is stuck or was away.
double? strengthTrend(
  Exercise exercise,
  List<ExerciseSession> sessions, {
  double? bodyKg,
}) {
  final values = [
    for (final session in sessions.reversed)
      ?sessionMax(exercise, session.sets, bodyKg: bodyKg),
  ];
  if (values.length < 4) return null;
  final start = max(values[0], values[1]);
  final recent = min(4, values.length ~/ 2);
  final end = values.sublist(values.length - recent).reduce(max);
  return end / start - 1;
}
