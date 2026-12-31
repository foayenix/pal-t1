import 'dart:math';

import '../../core/utils/format.dart';
import '../../models/exercise.dart';
import '../../models/plan.dart';
import '../../models/profile.dart';
import '../../models/workout.dart';

/// Decides what to aim for next, using nothing but the training log.
///
/// The method is double progression: add reps until every set reaches the top
/// of the range, then add the smallest weight and start again at the bottom.
/// docs/TRAINING.md explains each rule and the research behind it.
class Progression {
  const Progression(this.profile, {this.canAddLoad = true});

  final Profile profile;

  /// False for someone with no weights at all, who can only add reps.
  final bool canAddLoad;

  static const _comebackDays = 14;
  static const _longComebackDays = 28;

  /// A jump bigger than this needs extra reps first.
  static const _bigJump = .10;

  /// How much lighter a set gets for each rep it gives up, roughly.
  static const _perRep = .03;

  /// Roughly what someone lifts of themselves in a pull-up or dip, in kg. Only
  /// used to judge how big a jump in added weight really is.
  static const _bodyShare = 60;

  /// [history] is newest first and holds finished sessions of [exercise].
  Target next({
    required Exercise exercise,
    required PlanItem item,
    required List<ExerciseSession> history,
    required DateTime now,
    Exercise? harder,
  }) {
    final sessions = history.where((s) => s.sets.isNotEmpty).toList();
    if (sessions.isEmpty) return _first(exercise, item);
    if (exercise.isCardio) return _cardio(item, sessions.first);

    final last = _Work.of(sessions.first, exercise);
    final step = profile.unit.toKg(profile.stepFor(exercise.load));
    final days = daysBetween(sessions.first.date, now);
    if (days > _comebackDays) {
      return _comeback(exercise, item, last, step, days);
    }

    if (exercise.load == LoadType.assisted) {
      return _assisted(exercise, item, sessions, last, step, harder);
    }
    if (last.weightKg == 0) {
      return _unloaded(exercise, item, last, step, harder);
    }
    return _loaded(exercise, item, sessions, last, step);
  }

  Target _first(Exercise exercise, PlanItem item) {
    final goal =
        '${range(item.repMin, item.repMax)} '
        '${measureWord(exercise.measure)}';
    final why = switch (exercise) {
      Exercise(isCardio: true) =>
        'First time here. Keep a pace where you can still talk.',
      Exercise(
        measure: Measure.seconds,
        usesWeight: true,
        load: LoadType.dumbbell,
      ) =>
        'First time here. Pick a weight you can carry for $goal without '
            'losing your grip.',
      Exercise(measure: Measure.seconds) =>
        'First time here. Hold until your form starts to slip, then stop.',
      Exercise(load: LoadType.band) =>
        'First time here. Pick a band that makes the last 2 reps hard.',
      Exercise(load: LoadType.assisted) =>
        'First time here. Start with about half your body weight as help, '
            'then change it until $goal feel hard.',
      Exercise(load: LoadType.bodyweight) =>
        'First time here. Stop each set with about 2 good reps left.',
      _ =>
        'First time here, so PAL has no number for you yet. Start light and '
            'add weight each set until $goal feel hard with 2 reps left.',
    };
    return _target(item, why: why, reason: TargetReason.first);
  }

  Target _cardio(PlanItem item, ExerciseSession last) {
    final minutes = last.sets.map((set) => set.reps).reduce(max);
    final aim = min(max(minutes + 1, item.repMin), item.repMax);
    return _target(
      item,
      aim: aim,
      why: minutes >= item.repMax
          ? 'You did $minutes minutes last time. Add resistance or incline '
                'instead of time.'
          : 'You did ${plural(minutes, 'minute')} last time. Add one more.',
      reason: TargetReason.addReps,
    );
  }

  Target _comeback(
    Exercise exercise,
    PlanItem item,
    _Work last,
    double step,
    int days,
  ) {
    final long = days > _longComebackDays;
    final percent = long ? 20 : 10;
    final away = 'It has been ${span(days)}';
    if (last.weightKg == 0) {
      return _target(
        item,
        aim: max(1, (last.lowest * (1 - percent / 100)).floor()),
        why:
            '$away. Start a little below your last set of ${last.lowest} and '
            'build back up.',
        reason: TargetReason.comeback,
      );
    }
    if (exercise.load == LoadType.assisted) {
      return _target(
        item,
        weightKg: last.weightKg + step,
        why: '$away, so this starts with a little more help.',
        reason: TargetReason.comeback,
      );
    }
    final next = _lighter(exercise, last.weightKg, percent / 100, step);
    return _target(
      item,
      weightKg: next,
      why:
          '$away, so this starts ${next == 0 ? 'without extra weight' : '$percent% lighter'}. '
          'Add weight again as soon as every set reaches ${item.repMax}.',
      reason: TargetReason.comeback,
    );
  }

  Target _loaded(
    Exercise exercise,
    PlanItem item,
    List<ExerciseSession> sessions,
    _Work last,
    double step,
  ) {
    final kg = last.weightKg;
    final jump = step / _moved(exercise, kg);
    final word = measureWord(exercise.measure);
    final top = jump > _bigJump
        ? max(
            item.repMax,
            min(item.repMax + 5, item.repMin + (jump / _perRep).ceil()),
          )
        : item.repMax;
    final reps = last.reps.join(', ');
    final now = weight(kg, profile.unit);
    final previous = sessions.length > 1
        ? _Work.of(sessions[1], exercise)
        : null;
    final allSets = last.reps.length >= last.planned;
    final easy = last.effort == Effort.easy;
    final hard = last.effort == Effort.hard;

    if (allSets && last.lowest >= top) {
      final heldBefore =
          previous != null &&
          _same(previous.weightKg, kg) &&
          previous.lowest >= top;
      if (hard && !heldBefore) {
        return _target(
          item,
          max: top,
          aim: top,
          weightKg: kg,
          why:
              'You got every rep at $now, but it took everything. Do it once '
              'more before adding weight.',
          reason: TargetReason.repeat,
        );
      }
      final steps = easy && 2 * jump <= _bigJump ? 2 : 1;
      final next = kg + step * steps;
      return _target(
        item,
        weightKg: next,
        why:
            '${easy ? 'Every set reached $top and felt easy' : 'Every set reached $top'}'
            ' at $now. Up to ${weight(next, profile.unit)}, back to '
            '${item.repMin} $word or more.',
        reason: TargetReason.addWeight,
      );
    }

    if (allSets && easy && last.lowest >= item.repMin && jump <= _bigJump) {
      final next = kg + step;
      return _target(
        item,
        weightKg: next,
        why:
            '$now felt easy at $reps $word. Up to '
            '${weight(next, profile.unit)}.',
        reason: TargetReason.addWeight,
      );
    }

    if (last.lowest < item.repMin) {
      final missedBefore =
          previous != null &&
          previous.weightKg <= kg + .01 &&
          previous.lowest < item.repMin;
      final farOff = last.reps.first < item.repMin * .7;
      if (missedBefore || farOff) {
        final next = _lighter(exercise, kg, .10, step);
        return _target(
          item,
          weightKg: next,
          why: farOff
              ? 'You got ${last.reps.first} $word at $now and the goal starts '
                    'at ${item.repMin}. Down to ${_added(next)}.'
              : 'Below ${item.repMin} $word two sessions in a row. Down to '
                    '${_added(next)}, then build back up.',
          reason: TargetReason.backOff,
        );
      }
      return _target(
        item,
        weightKg: kg,
        why:
            'You got $reps at $now. Same weight, and aim for at least '
            '${item.repMin} in every set.',
        reason: TargetReason.repeat,
      );
    }

    if (!allSets) {
      return _target(
        item,
        max: top,
        aim: min(top, last.lowest),
        weightKg: kg,
        why:
            'You did ${last.reps.length} of ${last.planned} sets last time. '
            'Same weight, and finish all ${item.sets}.',
        reason: TargetReason.repeat,
      );
    }

    if (_stuck(sessions, exercise, kg)) {
      final next = _lighter(exercise, kg, .10, step);
      return _target(
        item,
        weightKg: next,
        why:
            'Three sessions at $now without an extra rep. Down to '
            '${_added(next)}, then build back up past it.',
        reason: TargetReason.plateau,
      );
    }

    final aim = min(top, last.lowest + 1);
    return _target(
      item,
      max: top,
      aim: aim,
      weightKg: kg,
      why: top > item.repMax
          ? 'You got $reps. The next step up is ${(jump * 100).round()}% '
                'heavier, so build to $top $word first.'
          : 'You got $reps at $now. Same weight, one more '
                '${measureWord(exercise.measure, 1)} where you can.',
      reason: TargetReason.addReps,
    );
  }

  Target _unloaded(
    Exercise exercise,
    PlanItem item,
    _Work last,
    double step,
    Exercise? harder,
  ) {
    final word = measureWord(exercise.measure);
    final reps = last.reps.join(', ');
    final allSets = last.reps.length >= last.planned;
    if (!allSets || last.lowest < item.repMax) {
      final gain = exercise.measure == Measure.seconds ? 5 : 1;
      return _target(
        item,
        aim: min(item.repMax, last.lowest + gain),
        why: allSets
            ? 'You got $reps last time. Add '
                  '${gain == 1 ? 'one more' : '$gain'} ${measureWord(exercise.measure, gain)} '
                  'per set.'
            : 'You did ${last.reps.length} of ${last.planned} sets last time. '
                  'Finish all ${item.sets} today.',
        reason: allSets ? TargetReason.addReps : TargetReason.repeat,
      );
    }

    final reached = 'Every set reached ${item.repMax} $word.';
    if (exercise.load == LoadType.band) {
      return _target(
        item,
        why: '$reached Use a stronger band or stand further away.',
        reason: TargetReason.moveUp,
      );
    }
    if (harder != null) {
      return _target(
        item,
        aim: item.repMax,
        why: '$reached You are ready for the ${harder.name}.',
        reason: TargetReason.moveUp,
      );
    }
    final loadable =
        exercise.measure == Measure.reps &&
        (exercise.compound ||
            exercise.pattern == MovePattern.backExtension ||
            exercise.pattern == MovePattern.calfRaise ||
            exercise.pattern == MovePattern.hipThrust);
    if (loadable && canAddLoad) {
      return _target(
        item,
        weightKg: step,
        why:
            '$reached Add ${weight(step, profile.unit)}: hold a dumbbell or '
            'use a belt.',
        reason: TargetReason.addWeight,
      );
    }
    final cap = exercise.measure == Measure.seconds ? 60 : item.repMax + 10;
    final gain = exercise.measure == Measure.seconds ? 5 : 2;
    final aim = min(cap, last.lowest + gain);
    return _target(
      item,
      max: max(item.repMax, aim),
      aim: aim,
      why: last.lowest >= cap
          ? 'You are at $cap $word. Slow down to make it harder.'
          : '$reached Go for $aim, or slow down to make it harder.',
      reason: TargetReason.addReps,
    );
  }

  Target _assisted(
    Exercise exercise,
    PlanItem item,
    List<ExerciseSession> sessions,
    _Work last,
    double step,
    Exercise? harder,
  ) {
    final help = weight(last.weightKg, profile.unit);
    final allSets = last.reps.length >= last.planned;
    if (allSets &&
        (last.lowest >= item.repMax ||
            (last.effort == Effort.easy && last.lowest >= item.repMin))) {
      final next = last.weightKg - step;
      if (next < step / 2) {
        return _target(
          item,
          weightKg: last.weightKg,
          aim: item.repMax,
          why:
              'You need almost no help now. '
              '${harder == null ? 'Try it without.' : 'You are ready for the ${harder.name}.'}',
          reason: TargetReason.moveUp,
        );
      }
      return _target(
        item,
        weightKg: next,
        why:
            'Every set was solid with $help of help. Down to '
            '${weight(next, profile.unit)}.',
        reason: TargetReason.lessHelp,
      );
    }
    final previous = sessions.length > 1
        ? _Work.of(sessions[1], exercise)
        : null;
    if (last.lowest < item.repMin &&
        previous != null &&
        previous.lowest < item.repMin) {
      final next = last.weightKg + step;
      return _target(
        item,
        weightKg: next,
        why:
            'Below ${item.repMin} reps two sessions in a row. Up to '
            '${weight(next, profile.unit)} of help, then lower it again.',
        reason: TargetReason.backOff,
      );
    }
    return _target(
      item,
      weightKg: last.weightKg,
      aim: min(item.repMax, max(item.repMin, last.lowest + 1)),
      why:
          'You got ${last.reps.join(', ')} with $help of help. Same help, one '
          'more rep where you can.',
      reason: TargetReason.addReps,
    );
  }

  /// Three sessions in a row with the same weight and no more reps in total.
  bool _stuck(List<ExerciseSession> sessions, Exercise exercise, double kg) {
    if (sessions.length < 3) return false;
    final works = [
      for (final session in sessions.take(3)) _Work.of(session, exercise),
    ];
    if (works.any((work) => !_same(work.weightKg, kg))) return false;
    if (works.any((work) => work.reps.length != works.first.reps.length)) {
      return false;
    }
    final totals = [
      for (final work in works) work.reps.fold(0, (a, b) => a + b),
    ];
    return totals[0] <= totals[1] && totals[0] <= totals[2];
  }

  static double _moved(Exercise exercise, double kg) =>
      exercise.load == LoadType.bodyweight ? kg + _bodyShare : kg;

  /// At least one step lighter, rounded down to a weight that can be loaded.
  /// Never less than one step, except for weight added to a bodyweight
  /// exercise, which can go back to none.
  double _lighter(Exercise exercise, double kg, double part, double step) {
    final less = kg - _moved(exercise, kg) * part;
    final next = min((less / step + 1e-6).floor() * step, kg - step);
    return max(exercise.load == LoadType.bodyweight ? 0 : step, next);
  }

  /// A weight, or words for a bodyweight exercise with nothing added.
  String _added(double kg) =>
      kg == 0 ? 'no extra weight' : weight(kg, profile.unit);

  static bool _same(double a, double b) => (a - b).abs() < .01;

  Target _target(
    PlanItem item, {
    required String why,
    required TargetReason reason,
    double? weightKg,
    int? aim,
    int? max,
  }) => Target(
    sets: item.sets,
    repMin: item.repMin,
    repMax: max ?? item.repMax,
    aim: aim ?? item.repMin,
    rest: item.rest,
    weightKg: weightKg == 0 ? null : weightKg,
    reason: reason,
    why: why,
  );
}

/// The part of a session that counts: the sets at its main weight.
class _Work {
  const _Work(this.weightKg, this.reps, this.planned, this.effort);

  factory _Work.of(ExerciseSession session, Exercise exercise) {
    final assisted = exercise.load == LoadType.assisted;
    final counts = <double, int>{};
    for (final set in session.sets) {
      counts.update(set.weightKg ?? 0, (n) => n + 1, ifAbsent: () => 1);
    }
    // The weight most sets were done with. On a tie, the harder one.
    final weightKg = counts.keys.reduce((a, b) {
      if (counts[a] != counts[b]) return counts[a]! > counts[b]! ? a : b;
      return assisted ? min(a, b) : max(a, b);
    });
    final reps = [
      for (final set in session.sets)
        if (assisted
            ? (set.weightKg ?? 0) <= weightKg + .01
            : (set.weightKg ?? 0) >= weightKg - .01)
          set.reps,
    ];
    // Lighter sets still count as done, so a drop set is not a missed set.
    final lighter = session.sets.length - reps.length;
    return _Work(
      weightKg,
      reps,
      max(1, session.plannedSets - lighter),
      session.effort,
    );
  }

  final double weightKg;
  final List<int> reps;
  final int planned;
  final Effort? effort;

  int get lowest => reps.reduce(min);
}
