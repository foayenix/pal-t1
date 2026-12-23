import '../../core/utils/format.dart';
import '../../models/check_in.dart';
import '../../models/exercise.dart';
import '../../models/library.dart';
import '../../models/muscle.dart';
import '../../models/plan.dart';
import '../../models/profile.dart';
import 'volume.dart';

/// Photos closer together than this show light and posture, not growth.
const minDaysToCompare = 28;

/// Photos closer together than this say too little to change a plan over.
const minDaysToAdjust = 56;

class CheckInAdvice {
  const CheckInAdvice(this.notes, this.proposals);

  final List<String> notes;
  final List<PlanProposal> proposals;
}

/// Turns what someone saw in their photos into at most two plan changes.
///
/// Photos can only ever change how many sets an area gets. Weight and reps
/// come from the training log, because a photo cannot show how strong
/// someone is.
CheckInAdvice adviseFromPhotos({
  required Plan plan,
  required Library library,
  required Profile profile,
  required int days,
  required Map<MuscleGroup, Change> changes,

  /// Planned sessions in the period, and how many were done.
  required int sessionsPlanned,
  required int sessionsDone,

  /// Strength change of an area's lifts over the period, as a part of the
  /// start: .05 is 5% stronger. Missing when there is too little to compare.
  required Map<MuscleGroup, double> strength,
}) {
  final notes = <String>[];
  final same = [
    for (final entry in changes.entries)
      if (entry.value == Change.same) entry.key,
  ];
  final more = [
    for (final entry in changes.entries)
      if (entry.value == Change.more) entry.key,
  ];
  if (more.isNotEmpty) {
    notes.add(
      'You see progress in your ${_names(more)}. That part of the plan '
      'stays as it is.',
    );
  }
  if (same.isEmpty) return CheckInAdvice(notes, const []);

  if (days < minDaysToAdjust) {
    notes.add(
      '${span(days)} is too short to judge your ${_names(same)}. '
      'Compare again when your photos are 8 weeks apart.',
    );
    return CheckInAdvice(notes, const []);
  }
  if (sessionsPlanned > 0 && sessionsDone < sessionsPlanned * .7) {
    notes.add(
      'You trained $sessionsDone of about $sessionsPlanned planned '
      'sessions. More sets will not fix that. Fewer days that you always '
      'make would.',
    );
    return CheckInAdvice(notes, const []);
  }

  final weekly = weeklyPlanSets(plan, library);
  final (_, cap) = weeklyRange(profile.experience);
  final proposals = <PlanProposal>[];
  for (final group in same) {
    final area = group.label.toLowerCase();
    final gain = strength[group];
    if (gain != null && gain >= .05) {
      notes.add(
        'Your lifts for $area went up ${(gain * 100).round()}%. Size '
        'follows strength more slowly, so keep going as you are.',
      );
      continue;
    }
    final muscle = _leastTrained(group, weekly);
    final sets = weekly[muscle] ?? 0;
    if (sets >= cap - 1) {
      notes.add(
        'Your $area already ${group.isPlural ? 'get' : 'gets'} '
        '${number(sets)} sets a week, which is as much as is likely to help. '
        'Look at effort first: finish sets with 1 to 3 reps left.',
      );
      continue;
    }
    if (proposals.length == 2) {
      notes.add(
        'Your $area can wait. Change two things at a time, so you can '
        'see what works.',
      );
      continue;
    }
    final spot = _bestSpot(plan, library, muscle);
    if (spot == null) {
      notes.add(
        'No day trains your $area directly. Add it to a day in your '
        'plan.',
      );
      continue;
    }
    final (day, item, exercise) = spot;
    proposals.add(
      PlanProposal(
        dayId: day.id,
        exerciseId: item.exerciseId,
        fromSets: item.sets,
        toSets: item.sets + 2,
        group: group,
        why:
            'Your $area ${group.isPlural ? 'look' : 'looks'} the same after '
            '${span(days)} and ${group.isPlural ? 'get' : 'gets'} '
            '${number(sets)} sets a week. Two more sets of ${exercise.name} on '
            '${weekdayName(day.weekday)} make it ${number(sets + 2)}.',
      ),
    );
  }
  return CheckInAdvice(notes, proposals);
}

String _names(List<MuscleGroup> groups) =>
    joinWords(groups.map((group) => group.label.toLowerCase()));

/// The main muscle of [group] with the fewest sets.
Muscle _leastTrained(MuscleGroup group, MuscleSets weekly) {
  final main = group.muscles.where((muscle) => muscle.share == 1).toList()
    ..sort((a, b) => (weekly[a] ?? 0).compareTo(weekly[b] ?? 0));
  return main.first;
}

/// Where extra sets for [muscle] fit best: a single-muscle exercise that does
/// not already have many sets, so the day grows as little as possible.
(PlanDay, PlanItem, Exercise)? _bestSpot(
  Plan plan,
  Library library,
  Muscle muscle,
) {
  (PlanDay, PlanItem, Exercise)? best;
  var bestScore = double.negativeInfinity;
  for (final day in plan.days) {
    for (final item in day.items) {
      final exercise = library.exercise(item.exerciseId);
      if (exercise == null || !exercise.primary.contains(muscle)) continue;
      if (item.sets > 4) continue;
      final score =
          (exercise.compound ? 0 : 2) -
          item.sets -
          day.items.length * .2 -
          exercise.primary.length * .5;
      if (score > bestScore) {
        bestScore = score.toDouble();
        best = (day, item, exercise);
      }
    }
  }
  return best;
}
