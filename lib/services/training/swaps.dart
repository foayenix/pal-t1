import '../../models/exercise.dart';
import '../../models/library.dart';
import '../../models/muscle.dart';

/// How well [other] can take the place of [exercise], from 0 upwards.
double similarity(Exercise exercise, Exercise other) {
  final shared = exercise.primary
      .where(other.primary.contains)
      .length
      .toDouble();
  if (shared == 0) return 0;
  final all = {...exercise.primary, ...other.primary}.length;
  return 2 * shared / all +
      (exercise.pattern == other.pattern ? 2 : 0) +
      (exercise.compound == other.compound ? 1 : 0) +
      other.rank * .1;
}

/// Exercises that train the same thing, best match first.
List<Exercise> alternatives(
  Exercise exercise,
  Library library, {
  required Set<String> equipment,
  Set<String> exclude = const {},
}) {
  final scored =
      [
          for (final other in library.exercises)
            if (other.id != exercise.id &&
                !exclude.contains(other.id) &&
                !other.isCardio &&
                other.canDoWith(equipment))
              (other, similarity(exercise, other)),
        ]
        ..removeWhere((entry) => entry.$2 == 0)
        ..sort((a, b) {
          final byScore = b.$2.compareTo(a.$2);
          return byScore != 0 ? byScore : a.$1.name.compareTo(b.$1.name);
        });
  return [for (final entry in scored) entry.$1];
}

/// The exercises that fit an equipment photo, the most useful one first:
/// already in today's workout, then for today's muscles, then the rest.
List<Exercise> forEquipment(
  String equipmentId,
  Library library, {
  Set<String> todayExercises = const {},
  Set<MuscleGroup> todayGroups = const {},
}) {
  int order(Exercise exercise) {
    if (todayExercises.contains(exercise.id)) return 0;
    if (exercise.primaryGroups.any(todayGroups.contains)) return 1;
    return 2;
  }

  return library.exercisesFor(equipmentId)..sort((a, b) {
    final byToday = order(a).compareTo(order(b));
    return byToday != 0 ? byToday : b.rank.compareTo(a.rank);
  });
}
