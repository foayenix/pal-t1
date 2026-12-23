import '../../models/exercise.dart';
import '../../models/library.dart';
import '../../models/muscle.dart';
import '../../models/plan.dart';
import '../../models/workout.dart';
import 'swaps.dart';

enum Fit {
  /// Part of the workout that is going on.
  now,

  /// Planned for the day that comes next.
  planned,

  /// Trains what the current or next workout is about.
  suits,

  /// Planned for another day.
  otherDay,

  /// Another day trains the same area.
  otherArea,

  /// Nothing in the plan trains this.
  nowhere,
}

/// What an exercise means for the person at this moment.
class EquipmentFit {
  const EquipmentFit(this.fit, {this.day, this.item, this.instead});

  final Fit fit;

  /// The plan day this is about, when there is one.
  final PlanDay? day;

  /// The planned sets and reps, when the exercise is in the plan.
  final PlanItem? item;

  /// An exercise of the current or next workout that this could replace.
  final Exercise? instead;
}

EquipmentFit fitOf(
  Exercise exercise, {
  required Library library,
  required Plan? plan,

  /// The day of the running workout, or else the one that comes next.
  required PlanDay? day,
  required Workout? active,
}) {
  PlanItem? itemIn(PlanDay? day) => day?.items
      .where((item) => item.exerciseId == exercise.id)
      .firstOrNull;

  if (active != null) {
    if (active.exercises.any((e) => e.exerciseId == exercise.id)) {
      return EquipmentFit(Fit.now, day: day, item: itemIn(day));
    }
  } else if (itemIn(day) case final item?) {
    return EquipmentFit(Fit.planned, day: day, item: item);
  }

  // What could still make room. Sets that are done belong to their exercise.
  final open = [
    if (active != null)
      for (final logged in active.exercises)
        if (logged.sets.every((set) => !set.done)) logged.exerciseId,
    if (active == null)
      for (final item in day?.items ?? const <PlanItem>[]) item.exerciseId,
  ];
  final groups = <MuscleGroup>{
    ...?day?.groups,
    if (active != null)
      for (final logged in active.exercises)
        ...?library.exercise(logged.exerciseId)?.primaryGroups,
  };
  if (exercise.isCardio || exercise.primaryGroups.any(groups.contains)) {
    Exercise? instead;
    var best = 0.0;
    for (final id in open) {
      final other = library.exercise(id);
      if (other == null || exercise.isCardio) continue;
      final score = similarity(other, exercise);
      if (score > best) {
        best = score;
        instead = other;
      }
    }
    return EquipmentFit(Fit.suits, day: day, instead: instead);
  }

  for (final other in plan?.days ?? const <PlanDay>[]) {
    if (itemIn(other) case final item?) {
      return EquipmentFit(Fit.otherDay, day: other, item: item);
    }
  }
  for (final other in plan?.days ?? const <PlanDay>[]) {
    if (exercise.primaryGroups.any(other.groups.contains)) {
      return EquipmentFit(Fit.otherArea, day: other);
    }
  }
  return const EquipmentFit(Fit.nowhere);
}
