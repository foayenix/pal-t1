import 'package:flutter_test/flutter_test.dart';
import 'package:pal_app/models/exercise.dart';
import 'package:pal_app/models/plan.dart';
import 'package:pal_app/models/profile.dart';
import 'package:pal_app/models/workout.dart';
import 'package:pal_app/services/training/progression.dart';

import '../helpers.dart';

final _today = DateTime(2026, 3, 30);

/// A session [daysAgo] days ago with the same weight for every set.
ExerciseSession _session(
  int daysAgo,
  double? kg,
  List<int> reps, {
  Effort? effort,
  int? planned,
}) => ExerciseSession(
  workoutId: daysAgo,
  date: _today.subtract(Duration(days: daysAgo)),
  effort: effort,
  plannedSets: planned ?? reps.length,
  sets: [
    for (final (i, count) in reps.indexed)
      LoggedSet(id: i, reps: count, weightKg: kg, doneAt: _today),
  ],
);

PlanItem _item(String id, {int sets = 3, int min = 6, int max = 10}) =>
    PlanItem(exerciseId: id, sets: sets, repMin: min, repMax: max, rest: 120);

Target _next(
  String id,
  List<ExerciseSession> history, {
  int sets = 3,
  int min = 6,
  int max = 10,
  Profile profile = const Profile(),
  bool canAddLoad = true,
}) {
  final exercise = library.exercise(id)!;
  return Progression(profile, canAddLoad: canAddLoad).next(
    exercise: exercise,
    item: _item(id, sets: sets, min: min, max: max),
    history: history,
    now: _today,
    harder: library.exercise(exercise.harder),
  );
}

void main() {
  const bench = 'barbell_bench_press';

  test('never invents a weight for a first session', () {
    final target = _next(bench, const []);
    expect(target.weightKg, isNull);
    expect(target.reason, TargetReason.first);
    expect(target.why, contains('no number for you yet'));
  });

  group('adding weight', () {
    test('every set at the top adds the smallest step', () {
      final target = _next(bench, [
        _session(3, 60, [10, 10, 10]),
      ]);
      expect(target.weightKg, 62.5);
      expect(target.aim, 6);
      expect(target.reason, TargetReason.addWeight);
      expect(target.why, contains('62.5 kg'));
    });

    test('an easy session at the top adds two steps when that stays small', () {
      expect(
        _next(bench, [
          _session(3, 60, [10, 10, 10], effort: Effort.easy),
        ]).weightKg,
        65,
      );
      // Two steps on 30 kg would be a 17% jump.
      expect(
        _next(bench, [
          _session(3, 30, [10, 10, 10], effort: Effort.easy),
        ]).weightKg,
        32.5,
      );
    });

    test('an easy session inside the range adds one step', () {
      final target = _next(bench, [
        _session(3, 60, [8, 8, 8], effort: Effort.easy),
      ]);
      expect(target.weightKg, 62.5);
    });

    test(
      'a session at the limit is repeated once, then the weight goes up',
      () {
        final hard = _session(3, 60, [10, 10, 10], effort: Effort.hard);
        final once = _next(bench, [hard]);
        expect(once.weightKg, 60);
        expect(once.reason, TargetReason.repeat);
        final twice = _next(bench, [
          hard,
          _session(7, 60, [10, 10, 10], effort: Effort.hard),
        ]);
        expect(twice.weightKg, 62.5);
      },
    );

    test('uses the steps of the person\'s own unit', () {
      const pounds = Profile(unit: WeightUnit.lb);
      final kg = WeightUnit.lb.toKg(135);
      final target = _next(bench, [
        _session(3, kg, [10, 10, 10]),
      ], profile: pounds);
      expect(WeightUnit.lb.fromKg(target.weightKg!), closeTo(140, .001));
      expect(target.why, contains('140 lb'));
    });

    test('uses a step the person changed', () {
      const micro = Profile(steps: {LoadType.barbell: 1});
      expect(
        _next(bench, [
          _session(3, 60, [10, 10, 10]),
        ], profile: micro).weightKg,
        61,
      );
    });
  });

  group('adding reps', () {
    test('inside the range the weight stays and one rep is added', () {
      final target = _next(bench, [
        _session(3, 60, [9, 8, 7]),
      ]);
      expect(target.weightKg, 60);
      expect(target.aim, 8);
      expect(target.reason, TargetReason.addReps);
    });

    test('a big jump between dumbbells needs extra reps first', () {
      const raise = 'dumbbell_lateral_raise';
      // From 8 to 10 kg is 25%.
      final target = _next(
        raise,
        [
          _session(3, 8, [15, 15, 15]),
        ],
        min: 10,
        max: 15,
      );
      expect(target.weightKg, 8);
      expect(target.repMax, 19);
      expect(target.why, contains('25% heavier'));
      final ready = _next(
        raise,
        [
          _session(3, 8, [19, 19, 19]),
        ],
        min: 10,
        max: 15,
      );
      expect(ready.weightKg, 10);
    });

    test('an unfinished session is repeated in full', () {
      final target = _next(bench, [
        _session(3, 60, [10, 10], planned: 3),
      ]);
      expect(target.weightKg, 60);
      expect(target.why, contains('2 of 3 sets'));
    });
  });

  group('taking weight off', () {
    test('one miss is repeated, a second one goes 10% down', () {
      final once = _next(bench, [
        _session(3, 60, [6, 5, 4]),
      ]);
      expect(once.weightKg, 60);
      expect(once.reason, TargetReason.repeat);
      final twice = _next(bench, [
        _session(3, 60, [6, 5, 4]),
        _session(7, 60, [6, 5, 5]),
      ]);
      expect(twice.weightKg, 52.5);
      expect(twice.reason, TargetReason.backOff);
    });

    test('a weight that is far too heavy goes down at once', () {
      final target = _next(bench, [
        _session(3, 80, [3, 2, 2]),
      ]);
      expect(target.weightKg, 70);
      expect(target.reason, TargetReason.backOff);
    });

    test('three sessions without a new rep back off', () {
      final target = _next(bench, [
        _session(3, 60, [8, 8, 7]),
        _session(7, 60, [8, 8, 7]),
        _session(10, 60, [8, 8, 7]),
      ]);
      expect(target.reason, TargetReason.plateau);
      expect(target.weightKg, 52.5);
      // Still moving: one more rep than two sessions ago.
      final moving = _next(bench, [
        _session(3, 60, [8, 8, 8]),
        _session(7, 60, [8, 8, 7]),
        _session(10, 60, [8, 8, 7]),
      ]);
      expect(moving.reason, TargetReason.addReps);
    });

    test('a light weight still goes down by a whole step', () {
      final target = _next(
        'dumbbell_lateral_raise',
        [
          _session(3, 6, [8, 7, 6]),
          _session(7, 6, [8, 7, 7]),
        ],
        min: 10,
        max: 15,
      );
      expect(target.weightKg, 4);
    });
  });

  group('after a break', () {
    test('two weeks is normal', () {
      expect(
        _next(bench, [
          _session(14, 60, [8, 8, 8]),
        ]).weightKg,
        60,
      );
    });

    test('three weeks starts 10% lighter, six weeks 20%', () {
      final short = _next(bench, [
        _session(21, 60, [10, 10, 10]),
      ]);
      expect(short.weightKg, 52.5);
      expect(short.reason, TargetReason.comeback);
      final long = _next(bench, [
        _session(42, 60, [10, 10, 10]),
      ]);
      expect(long.weightKg, 47.5);
      expect(long.why, contains('6 weeks'));
    });

    test('bodyweight sets start a little lower', () {
      final target = _next(
        'push_up',
        [
          _session(21, null, [20, 18, 15]),
        ],
        min: 8,
        max: 15,
      );
      expect(target.weightKg, isNull);
      expect(target.aim, 13);
    });
  });

  group('bodyweight', () {
    test('adds reps, then moves to the harder version', () {
      expect(
        _next(
          'push_up',
          [
            _session(3, null, [10, 9, 8]),
          ],
          min: 8,
          max: 15,
        ).aim,
        9,
      );
      final ready = _next(
        'push_up',
        [
          _session(3, null, [15, 15, 15]),
        ],
        min: 8,
        max: 15,
      );
      expect(ready.reason, TargetReason.moveUp);
      expect(ready.why, contains('Feet-elevated Push-up'));
    });

    test('adds weight when there is no harder version', () {
      final target = _next(
        'pull_up',
        [
          _session(3, null, [10, 10, 10]),
        ],
        min: 5,
        max: 10,
      );
      expect(target.weightKg, 2.5);
      final next = _next(
        'pull_up',
        [
          _session(3, 2.5, [10, 10, 10]),
        ],
        min: 5,
        max: 10,
      );
      expect(next.weightKg, 5);
    });

    test('added weight can go back to none', () {
      final target = _next(
        'pull_up',
        [
          _session(3, 5, [4, 3, 3]),
          _session(7, 5, [4, 4, 3]),
        ],
        min: 5,
        max: 10,
      );
      expect(target.reason, TargetReason.backOff);
      expect(target.weightKg, isNull);
      expect(target.why, contains('Down to no extra weight'));

      final back = _next(
        'pull_up',
        [
          _session(21, 2.5, [8, 8, 8]),
        ],
        min: 5,
        max: 10,
      );
      expect(back.weightKg, isNull);
      expect(back.why, contains('starts without extra weight'));
    });

    test('keeps adding reps for someone who owns no weights', () {
      final target = _next(
        'pull_up',
        [
          _session(3, null, [10, 10, 10]),
        ],
        min: 5,
        max: 10,
        canAddLoad: false,
      );
      expect(target.weightKg, isNull);
      expect(target.aim, 12);
    });

    test('planks grow by seconds and stop at a minute', () {
      final target = _next(
        'plank',
        [
          _session(3, null, [30, 30, 30]),
        ],
        min: 20,
        max: 45,
      );
      expect(target.aim, 35);
      final long = _next(
        'plank',
        [
          _session(3, null, [60, 60, 60]),
        ],
        min: 20,
        max: 45,
      );
      expect(long.aim, 60);
      expect(long.why, contains('60 seconds'));
    });
  });

  group('assisted', () {
    const id = 'assisted_pull_up';
    test('solid sets take help away', () {
      final target = _next(
        id,
        [
          _session(3, 40, [12, 12, 12]),
        ],
        min: 8,
        max: 12,
      );
      expect(target.weightKg, 35);
      expect(target.reason, TargetReason.lessHelp);
    });

    test('two bad sessions add help', () {
      final target = _next(
        id,
        [
          _session(3, 30, [7, 6, 5]),
          _session(7, 30, [7, 7, 6]),
        ],
        min: 8,
        max: 12,
      );
      expect(target.weightKg, 35);
    });

    test('hardly any help left means it is time to try without', () {
      final target = _next(
        id,
        [
          _session(3, 5, [12, 12, 12]),
        ],
        min: 8,
        max: 12,
      );
      expect(target.reason, TargetReason.moveUp);
      expect(target.why, contains('Pull-up'));
    });
  });

  test('a lighter last set does not count as a missed set', () {
    final session = ExerciseSession(
      workoutId: 1,
      date: _today.subtract(const Duration(days: 3)),
      plannedSets: 3,
      sets: const [
        LoggedSet(id: 1, reps: 10, weightKg: 60),
        LoggedSet(id: 2, reps: 10, weightKg: 60),
        LoggedSet(id: 3, reps: 12, weightKg: 50),
      ],
    );
    expect(_next(bench, [session]).weightKg, 62.5);
  });

  test('every target is a weight that can be loaded and says why', () {
    for (final exercise in library.exercises.where((e) => !e.isCardio)) {
      for (final kg in [5.0, 12.5, 40.0, 100.0]) {
        for (final reps in [
          [3, 3, 3],
          [8, 8, 8],
          [15, 15, 15],
          [60, 60, 60],
        ]) {
          for (final days in [2, 20, 40]) {
            final weighted = !exercise.load.weightOptional;
            final added = _next(
              exercise.id,
              [for (var i = 0; i < 3; i++) _session(days + i * 3, 2.5, reps)],
              min: 8,
              max: 12,
            );
            expect(added.why, isNot(contains(' 0 kg')), reason: exercise.id);
            final target = _next(
              exercise.id,
              [_session(days, weighted ? kg : null, reps)],
              min: 8,
              max: 12,
            );
            expect(target.why, isNotEmpty);
            expect(target.why, isNot(contains('null')));
            expect(target.aim, greaterThan(0));
            if (weighted) {
              expect(target.weightKg, greaterThan(0), reason: exercise.id);
              // A light or missed session never leads to a big jump.
              expect(target.weightKg!, lessThanOrEqualTo(kg + 10));
            }
          }
        }
      }
    }
  });
}
