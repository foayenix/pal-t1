import 'dart:math';

import '../../core/utils/format.dart';
import '../../models/exercise.dart';
import '../../models/library.dart';
import '../../models/muscle.dart';
import '../../models/plan.dart';
import '../../models/profile.dart';

/// What the person wants one day to train.
class DayFocus {
  const DayFocus(this.weekday, this.groups);

  final int weekday;
  final List<MuscleGroup> groups;

  String get name => PlanDay.nameFor(groups);

  bool get _presses =>
      groups.contains(MuscleGroup.chest) ||
      groups.contains(MuscleGroup.shoulders);

  bool get _pulls => groups.contains(MuscleGroup.back);
}

/// True when [b] is the calendar day right after [a], Sunday to Monday too.
bool isNextDay(int a, int b) => a % 7 + 1 == b;

/// Turns a week of muscle groups into exercises, sets, reps and rests.
///
/// Every muscle has a weekly number of sets to reach. Each day takes its part
/// of that number and is filled with the exercises that cover most of what is
/// still missing: movements that train several muscles first, single-muscle
/// ones after that, until the time is up. The same answers always give the
/// same plan.
class PlanBuilder {
  PlanBuilder({
    required this.library,
    required this.profile,
    this.extraSets = const {},
  }) : _equipment = library.available(profile);

  final Library library;
  final Profile profile;

  /// Sets to add to the weekly number of a muscle that lags behind.
  final Map<Muscle, int> extraSets;
  final Set<String> _equipment;

  /// Seconds one set takes, without the rest after it.
  static const _setTime = 45;

  /// Seconds to walk to an exercise and set it up.
  static const _changeTime = 60;

  /// Seconds of warming up at the start of a session.
  static const warmUp = 300;

  int get _weeklySets => switch (profile.experience) {
    Experience.beginner => 10,
    Experience.regular => 12,
    Experience.experienced => 15,
  };

  /// More than this in one session adds little.
  double get _sessionCap => switch (profile.experience) {
    Experience.beginner => 7,
    Experience.regular => 9,
    Experience.experienced => 10,
  };

  bool get _strength => profile.goal == Goal.strength;

  /// Without equipment the first steps are harder, so more has to be allowed.
  int get _maxLevel => min(
    3,
    max(
      profile.experience.maxLevel + (_strength ? 1 : 0),
      _equipment.isEmpty ? 2 : 1,
    ),
  );

  Plan build(List<DayFocus> week, {required DateTime now}) {
    final days = [...week]..sort((a, b) => a.weekday.compareTo(b.weekday));
    final demand = _demand(days);
    final built = <PlanDay>[];
    // What earlier days could not fit, or did more of than planned.
    final owed = <Muscle, double>{};
    for (var i = 0; i < days.length; i++) {
      final left = {
        for (final MapEntry(key: muscle, value: sets) in demand[i].entries)
          muscle: sets + (owed[muscle] ?? 0),
      };
      built.add(
        PlanDay(
          id: 'd${i + 1}',
          weekday: days[i].weekday,
          groups: days[i].groups,
          items: _fill(days[i], left, built),
          focus: _armFocus(days, i),
        ),
      );
      owed.addAll(left);
    }
    return Plan(createdAt: now, days: built);
  }

  /// The default sets, reps and rest for an exercise added by hand.
  PlanItem itemFor(Exercise exercise, {bool main = false, int sets = 3}) {
    final (repMin, repMax) = _reps(exercise, main);
    return PlanItem(
      exerciseId: exercise.id,
      sets: exercise.isCardio ? 1 : sets,
      repMin: repMin,
      repMax: repMax,
      rest: _rest(exercise, main),
    );
  }

  /// Seconds a day takes, warm-up included.
  static int secondsFor(List<PlanItem> items, Library library) {
    var total = items.isEmpty ? 0 : warmUp;
    for (final item in items) {
      final exercise = library.exercise(item.exerciseId);
      if (exercise == null) continue;
      total += _changeTime + item.sets * _setSeconds(exercise, item);
    }
    return total;
  }

  static int _setSeconds(Exercise exercise, PlanItem item) =>
      switch (exercise.measure) {
        Measure.minutes => item.repMin * 60,
        Measure.seconds =>
          item.repMax * (exercise.unilateral ? 2 : 1) + item.rest,
        Measure.reps => _setTime + (exercise.unilateral ? 25 : 0) + item.rest,
      };

  // --- How many sets each day owes each muscle ---

  List<Map<Muscle, double>> _demand(List<DayFocus> days) {
    final weights = [
      for (var i = 0; i < days.length; i++)
        {
          for (final muscle in Muscle.values)
            if (days[i].groups.contains(muscle.group))
              muscle: _armWeight(days, i, muscle),
        },
    ];
    return [
      for (final day in weights)
        {
          for (final MapEntry(key: muscle, value: weight) in day.entries)
            muscle: min(
              (_weeklySets * muscle.share + (extraSets[muscle] ?? 0)) *
                  weight /
                  weights.fold(0.0, (sum, other) => sum + (other[muscle] ?? 0)),
              _sessionCap * max(.5, muscle.share) + (extraSets[muscle] ?? 0),
            ),
        },
    ];
  }

  /// The index of a day next to [i] that also trains arms, but from the other
  /// side: pulls next to a day that presses, or the reverse.
  int? _armNeighbour(List<DayFocus> days, int i) {
    final day = days[i];
    if (!day.groups.contains(MuscleGroup.arms) || day._presses == day._pulls) {
      return null;
    }
    for (var j = 0; j < days.length; j++) {
      final other = days[j];
      if (j == i || !other.groups.contains(MuscleGroup.arms)) continue;
      if (other._presses == other._pulls || other._presses == day._presses) {
        continue;
      }
      if (isNextDay(day.weekday, other.weekday) ||
          isNextDay(other.weekday, day.weekday)) {
        return j;
      }
    }
    return null;
  }

  /// Triceps already work on days that press and biceps on days that pull.
  /// When two arm days sit next to each other, each takes the arm muscle its
  /// other exercises use, so the other one can rest.
  double _armWeight(List<DayFocus> days, int i, Muscle muscle) {
    if (muscle != Muscle.biceps && muscle != Muscle.triceps) return 1;
    if (_armNeighbour(days, i) == null) return 1;
    final favoured = days[i]._presses ? Muscle.triceps : Muscle.biceps;
    return muscle == favoured ? 1 : .4;
  }

  String? _armFocus(List<DayFocus> days, int i) {
    final j = _armNeighbour(days, i);
    if (j == null) return null;
    final other = weekdayName(days[j].weekday);
    return days[i]._presses
        ? 'More triceps than biceps here. Your biceps get their main work on '
              '$other, with your back.'
        : 'More biceps than triceps here. Your triceps get their main work on '
              '$other.';
  }

  // --- Filling one day ---

  static const _fullBodyOrder = [
    MuscleGroup.legs,
    MuscleGroup.chest,
    MuscleGroup.back,
    MuscleGroup.shoulders,
    MuscleGroup.glutes,
    MuscleGroup.arms,
    MuscleGroup.core,
  ];

  /// The order that decides which area goes first. Early exercises gain the
  /// most strength, so the person's own order counts. Core goes last because
  /// a tired trunk makes heavy lifts less safe.
  List<MuscleGroup> _order(List<MuscleGroup> groups) {
    if (groups.length >= 5) {
      return _fullBodyOrder.where(groups.contains).toList();
    }
    return [
      ...groups.where((group) => group != MuscleGroup.core),
      ...groups.where((group) => group == MuscleGroup.core),
    ];
  }

  List<PlanItem> _fill(
    DayFocus day,
    Map<Muscle, double> left,
    List<PlanDay> earlier,
  ) {
    final order = _order(day.groups);
    final pool = library.exercises
        .where(
          (exercise) =>
              !exercise.isCardio &&
              exercise.level <= _maxLevel &&
              exercise.primaryGroups.any(day.groups.contains) &&
              exercise.canDoWith(_equipment),
        )
        .toList();
    final picks = <_Pick>[];
    final limit = profile.minutes * 60;
    final baseSets = profile.minutes < 45 ? 2 : 3;

    int time() =>
        PlanBuilder.secondsFor([for (final pick in picks) pick.item], library);

    bool tryAdd(Iterable<Exercise> options) {
      final ranked =
          options
              .where((e) => picks.every((pick) => pick.exercise.id != e.id))
              .map((e) => (e, _score(e, day, left, picks, earlier)))
              .toList()
            ..sort((a, b) {
              final byScore = b.$2.compareTo(a.$2);
              return byScore != 0 ? byScore : a.$1.id.compareTo(b.$1.id);
            });
      if (ranked.isEmpty) return false;
      final exercise = ranked.first.$1;
      final main =
          _strength &&
          exercise.main &&
          picks.where((pick) => pick.main).length < 2;
      final need = exercise.primary.map((m) => left[m] ?? 0).reduce(max);
      final sets = max(2, min(baseSets, need.ceil()));
      final pick = _Pick(
        exercise,
        itemFor(exercise, main: main, sets: sets),
        main,
      );
      picks.add(pick);
      if (time() > limit) {
        picks.removeLast();
        return false;
      }
      _take(left, exercise, sets);
      return true;
    }

    // One exercise for every area the person asked for.
    for (final group in order) {
      final covered = picks.any(
        (pick) => pick.exercise.primary.any(
          (muscle) => muscle.group == group && muscle.share >= .6,
        ),
      );
      if (covered) continue;
      tryAdd(
        pool.where(
          (exercise) => exercise.primary.any(
            (muscle) =>
                muscle.group == group &&
                muscle.share >= .6 &&
                (left[muscle] ?? 0) > 0,
          ),
        ),
      );
    }

    // Then whatever still misses most.
    while (tryAdd(
      pool.where((exercise) {
        final repeats = picks.any(
          (pick) => pick.exercise.pattern == exercise.pattern,
        );
        return _worth(exercise, left) > 0 &&
            exercise.primary.any(
              (muscle) => (left[muscle] ?? 0) >= (repeats ? 3 : 1.5),
            );
      }),
    )) {}

    // Then extra sets where there is time left.
    while (true) {
      final open =
          picks
              .where(
                (pick) =>
                    pick.item.sets < _maxSets(pick) &&
                    pick.need(left) >= 1 &&
                    _worth(pick.exercise, left) > 0,
              )
              .toList()
            ..sort((a, b) => b.need(left).compareTo(a.need(left)));
      if (open.isEmpty) break;
      final pick = open.first;
      final before = pick.item;
      pick.item = before.copyWith(sets: before.sets + 1);
      if (time() > limit) {
        pick.item = before;
        break;
      }
      _take(left, pick.exercise, 1);
    }

    picks.sort((a, b) {
      for (final (x, y) in [
        (_block(a), _block(b)),
        (a.main ? 0 : 1, b.main ? 0 : 1),
        (_groupIndex(a, order), _groupIndex(b, order)),
        (-a.exercise.rank, -b.exercise.rank),
      ]) {
        if (x != y) return x.compareTo(y);
      }
      return a.exercise.id.compareTo(b.exercise.id);
    });
    return [for (final pick in picks) pick.item];
  }

  /// Positive while an exercise does more for muscles that still need sets
  /// than it piles onto muscles that already have enough.
  double _worth(Exercise exercise, Map<Muscle, double> left) {
    var worth = 0.0;
    for (final muscle in exercise.primary) {
      final need = left[muscle];
      if (need == null) continue;
      worth += need > 0 ? min(3, need) : max(-3, need - 1);
    }
    return worth;
  }

  int _maxSets(_Pick pick) {
    if (pick.main) return 5;
    return profile.experience == Experience.beginner ? 3 : 4;
  }

  /// Heavy lifts, then single-muscle work, then calves, then core.
  int _block(_Pick pick) {
    final group = pick.exercise.primary.first.group;
    if (group == MuscleGroup.core) return 3;
    if (pick.exercise.pattern case MovePattern.calfRaise || MovePattern.carry) {
      return 2;
    }
    return pick.exercise.compound ? 0 : 1;
  }

  int _groupIndex(_Pick pick, List<MuscleGroup> order) {
    final index = pick.exercise.primary
        .map((muscle) => order.indexOf(muscle.group))
        .where((i) => i >= 0);
    return index.isEmpty ? order.length : index.reduce(min);
  }

  /// Books [sets] of [exercise]. Muscles that only help count for less than in
  /// the weekly totals the app shows, so an area the person asked for also
  /// gets exercises of its own.
  void _take(Map<Muscle, double> left, Exercise exercise, int sets) {
    for (final muscle in exercise.muscles) {
      if (left.containsKey(muscle)) {
        left[muscle] =
            left[muscle]! - sets * (exercise.primary.contains(muscle) ? 1 : .3);
      }
    }
  }

  double _score(
    Exercise exercise,
    DayFocus day,
    Map<Muscle, double> left,
    List<_Pick> today,
    List<PlanDay> earlier,
  ) {
    double value(Muscle muscle, double unwanted) {
      final need = left[muscle];
      if (need == null) return unwanted;
      if (need <= 0) return unwanted / 2;
      return min(2, need / 6) * (.5 + .5 * muscle.share);
    }

    var score = exercise.rank * .12;
    final wanted = [for (final m in exercise.primary) value(m, -.5)]
      ..sort((a, b) => b.compareTo(a));
    score += wanted.first;
    for (final extra in wanted.skip(1)) {
      score += extra * (extra > 0 ? .35 : 1);
    }
    for (final muscle in exercise.secondary) {
      score += .15 * value(muscle, -.35);
    }

    // Start every area with a lift that trains several muscles, and keep
    // preferring those while there is a lot left to do. Arms on a day that
    // pulls are the exception: a press there would tire the chest instead.
    if (exercise.compound) {
      final groups = exercise.primaryGroups;
      final pressOnPullDay =
          day._pulls &&
          !day._presses &&
          groups.length == 1 &&
          groups.first == MuscleGroup.arms;
      final first = !today.any(
        (pick) =>
            pick.exercise.compound &&
            pick.exercise.primaryGroups.any(groups.contains),
      );
      if (first && !pressOnPullDay) {
        score += .6;
      } else if (exercise.primary.any((muscle) => (left[muscle] ?? 0) >= 4)) {
        score += .3;
      }
    }

    // Different movements today, and different ones from earlier in the week.
    for (final pick in today) {
      if (pick.exercise.pattern == exercise.pattern) {
        score -= exercise.compound ? 1.2 : .6;
      } else if (_related(pick.exercise.pattern, exercise.pattern)) {
        score -= .3;
      }
    }
    for (final item in earlier.expand((day) => day.items)) {
      final other = library.exercise(item.exerciseId);
      if (other == null) continue;
      if (other.id == exercise.id) {
        // Repeating a main lift is how it gets stronger.
        score -= _strength && exercise.main ? .35 : .7;
      } else if (other.pattern == exercise.pattern) {
        score -= .35;
      } else if (_related(other.pattern, exercise.pattern)) {
        score -= .2;
      }
    }

    final hasWeights = _equipment.any(
      const {
        'dumbbells',
        'barbell',
        'cable_machine',
        'chest_press',
        'leg_press',
      }.contains,
    );
    if (hasWeights && exercise.level < 3) {
      if (exercise.needs.isEmpty &&
          exercise.primary.first.group != MuscleGroup.core) {
        score -= .5;
      }
      if (exercise.load == LoadType.band) score -= .8;
    }
    if (_strength && exercise.main) score += .5;
    return score;
  }

  static bool _related(MovePattern a, MovePattern b) {
    const families = [
      {MovePattern.horizontalPush, MovePattern.inclinePush, MovePattern.dip},
      {MovePattern.tricepsExtension, MovePattern.tricepsOverhead},
      {MovePattern.squat, MovePattern.lunge},
      {MovePattern.trunkFlexion, MovePattern.antiExtension},
      {MovePattern.verticalPull, MovePattern.pullover},
    ];
    return families.any((family) => family.contains(a) && family.contains(b));
  }

  // --- Reps and rest ---

  (int, int) _reps(Exercise exercise, bool main) {
    if (exercise.isCardio) return (10, 30);
    if (exercise.measure == Measure.seconds) {
      return exercise.pattern == MovePattern.carry ? (30, 45) : (20, 45);
    }
    if (exercise.load == LoadType.bodyweight && exercise.compound) {
      return switch (exercise.pattern) {
        MovePattern.verticalPull || MovePattern.dip => (5, 10),
        MovePattern.squat || MovePattern.lunge => (10, 20),
        _ => (8, 15),
      };
    }
    if (main) {
      return profile.experience == Experience.beginner ? (5, 8) : (3, 6);
    }
    const lightMoves = {
      MovePattern.lateralRaise,
      MovePattern.rearFly,
      MovePattern.calfRaise,
      MovePattern.trunkFlexion,
      MovePattern.antiExtension,
      MovePattern.antiRotation,
      MovePattern.hipAbduction,
      MovePattern.hipAdduction,
      MovePattern.wristCurl,
      MovePattern.backExtension,
    };
    if (lightMoves.contains(exercise.pattern)) return (10, 15);
    return switch (profile.goal) {
      Goal.muscle when exercise.compound =>
        exercise.load == LoadType.barbell ? (6, 10) : (8, 12),
      Goal.muscle => (10, 15),
      Goal.strength => exercise.compound ? (6, 10) : (8, 12),
      Goal.fitness => exercise.compound ? (8, 12) : (10, 15),
    };
  }

  int _rest(Exercise exercise, bool main) {
    if (exercise.isCardio) return 0;
    if (main) return 180;
    if (exercise.primary.first.group == MuscleGroup.core) return 60;
    if (!exercise.compound) return 75;
    return switch (exercise.load) {
      LoadType.barbell => 150,
      LoadType.bodyweight when exercise.level < 3 => 90,
      LoadType.band => 90,
      _ => 120,
    };
  }
}

class _Pick {
  _Pick(this.exercise, this.item, this.main);

  final Exercise exercise;
  PlanItem item;

  /// One of the heavy lifts of a strength day.
  final bool main;

  double need(Map<Muscle, double> left) =>
      exercise.primary.map((muscle) => left[muscle] ?? 0).reduce(max);
}
