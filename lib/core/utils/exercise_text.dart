import '../../models/exercise.dart';
import '../../models/muscle.dart';
import '../../models/plan.dart';
import '../../models/profile.dart';
import '../../models/workout.dart';
import 'format.dart';

/// "3 sets of 8 to 10 reps", "3 sets of 30 seconds" or "10 to 15 minutes".
String goalText(
  Exercise exercise, {
  required int sets,
  required int min,
  required int max,
}) {
  final amount = '${range(min, max)} ${measureWord(exercise.measure, max)}';
  if (exercise.isCardio) return amount;
  return '${plural(sets, 'set')} of $amount'
      '${exercise.unilateral ? ' each side' : ''}';
}

String itemGoal(Exercise exercise, PlanItem item) => goalText(
      exercise,
      sets: item.sets,
      min: item.repMin,
      max: item.repMax,
    );

String targetGoal(Exercise exercise, Target target) => goalText(
      exercise,
      sets: target.sets,
      min: target.repMin,
      max: target.repMax,
    );

/// "62.5 kg", "+10 kg" for weight added to the body, or null without weight.
String? loadText(Exercise exercise, double? kg, WeightUnit unit) {
  if (!exercise.usesWeight || kg == null) return null;
  if (exercise.load == LoadType.bodyweight) {
    return kg == 0 ? null : '+${weight(kg, unit)}';
  }
  return weight(kg, unit);
}

/// What one finished set was: "62.5 kg × 8", "12 reps" or "40 seconds".
String setText(Exercise exercise, LoggedSet set, WeightUnit unit) {
  final load = loadText(exercise, set.weightKg, unit);
  final amount = load == null || exercise.measure != Measure.reps
      ? '${set.reps} ${measureWord(exercise.measure, set.reps)}'
      : '${set.reps}';
  return load == null ? amount : '$load × $amount';
}

/// Several sets in short: "62.5 kg × 10, 10, 8", or one part per weight.
String setsText(
  Exercise exercise,
  Iterable<LoggedSet> sets,
  WeightUnit unit,
) {
  final parts = <(String?, List<int>)>[];
  for (final set in sets) {
    final load = loadText(exercise, set.weightKg, unit);
    if (parts.isNotEmpty && parts.last.$1 == load) {
      parts.last.$2.add(set.reps);
    } else {
      parts.add((load, [set.reps]));
    }
  }
  return parts.map((part) {
    final reps = part.$2.join(', ');
    return part.$1 == null
        ? '$reps ${measureWord(exercise.measure, part.$2.last)}'
        : '${part.$1} × $reps';
  }).join(' • ');
}

/// "chest" or "lats, biceps and rear shoulders".
String muscleText(Iterable<Muscle> muscles) =>
    joinWords(muscles.map((muscle) => muscle.label.toLowerCase()));

/// What changed compared with last time, in two or three words.
({String text, bool up})? changeOf(Target target) => switch (target.reason) {
      TargetReason.addWeight => (text: 'More weight', up: true),
      TargetReason.addReps => (text: 'More reps', up: true),
      TargetReason.lessHelp => (text: 'Less help', up: true),
      TargetReason.moveUp => (text: 'Ready for more', up: true),
      TargetReason.backOff => (text: 'Lighter', up: false),
      TargetReason.plateau => (text: 'Lighter, then past it', up: false),
      TargetReason.comeback => (text: 'Easy start', up: false),
      TargetReason.first => (text: 'New', up: false),
      TargetReason.repeat => (text: 'Same again', up: false),
      TargetReason.custom => null,
    };
