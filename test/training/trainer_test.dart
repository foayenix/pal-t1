import 'package:flutter_test/flutter_test.dart';
import 'package:pal_app/models/muscle.dart';
import 'package:pal_app/models/plan.dart';
import 'package:pal_app/models/workout.dart';
import 'package:pal_app/services/training/check_in_facts.dart';
import 'package:pal_app/services/training/trainer.dart';
import 'package:pal_app/services/training/volume.dart';

import '../helpers.dart';

PlanItem _item(String id) =>
    PlanItem(exerciseId: id, sets: 3, repMin: 8, repMax: 12, rest: 90);

Workout _workout(int id, DateTime date, String exercise, double kg) => Workout(
      id: id,
      name: 'Test',
      startedAt: date,
      finishedAt: date.add(const Duration(hours: 1)),
      exercises: [
        WorkoutExercise(
          id: id,
          exerciseId: exercise,
          target: target(),
          sets: [LoggedSet(id: id, reps: 8, weightKg: kg, doneAt: date)],
        ),
      ],
    );

void main() {
  group('the order of a day', () {
    List<String>? order(List<String> ids) =>
        compoundFirst([for (final id in ids) _item(id)], library)
            ?.map((item) => item.exerciseId)
            .toList();

    test('puts a press before the triceps exercise it needs', () {
      expect(
        order(['triceps_pushdown', 'barbell_bench_press']),
        ['barbell_bench_press', 'triceps_pushdown'],
      );
    });

    test('leaves exercises for other muscles where they are', () {
      expect(order(['barbell_curl', 'barbell_bench_press']), isNull);
      expect(order(['barbell_bench_press', 'triceps_pushdown']), isNull);
    });
  });

  group('warm-up', () {
    final trainer = Trainer(library, gymProfile);
    List<(double?, int)> sets(String id, double kg) => [
          for (final set in trainer.warmUp(library.exercise(id)!, kg))
            (set.weightKg, set.reps),
        ];

    test('climbs to the working weight', () {
      expect(sets('barbell_bench_press', 100), [(40, 8), (60, 5), (80, 3)]);
    });

    test('never goes below the empty bar', () {
      expect(sets('barbell_bench_press', 40), [(20, 8), (25, 5), (32.5, 3)]);
      expect(sets('barbell_bench_press', 20), isEmpty);
    });
  });

  test('lifted weight counts both dumbbells and both sides', () {
    Workout one(String id) => _workout(1, DateTime(2026), id, 20);
    expect(liftedKg(one('barbell_bench_press'), library), 160);
    expect(liftedKg(one('dumbbell_bench_press'), library), 320);
    expect(liftedKg(one('assisted_pull_up'), library), 0);
  });

  group('the log between two photos', () {
    final plan = Plan(createdAt: DateTime(2026), days: [
      for (final day in [1, 2, 4, 5])
        PlanDay(
          id: '$day',
          weekday: day,
          groups: const [MuscleGroup.chest],
          items: [_item('barbell_bench_press')],
        ),
    ]);
    // Newest first, one workout a week, 1 kg heavier each time.
    final workouts = [
      for (var week = 9; week >= 0; week--)
        _workout(week + 1, DateTime(2026, 1, 5 + week * 7),
            'barbell_bench_press', 60.0 + week),
    ];

    test('counts sessions and strength', () {
      final facts = CheckInFacts.from(
        plan: plan,
        workouts: workouts,
        library: library,
        from: DateTime(2026, 1, 5),
        to: DateTime(2026, 3, 15),
      );
      expect(facts.sessionsDone, 10);
      expect(facts.sessionsPlanned, 40);
      // From 61 to 69 kg: the best of the two sessions at each end.
      expect(facts.strength[MuscleGroup.chest], closeTo(8 / 61, .001));
      expect(facts.strength[MuscleGroup.back], isNull);
    });

    test('does not count the time before the first workout', () {
      final facts = CheckInFacts.from(
        plan: plan,
        workouts: workouts,
        library: library,
        from: DateTime(2025, 6),
        to: DateTime(2026, 3, 15),
      );
      expect(facts.sessionsPlanned, 40);
    });

    test('works without any workout', () {
      final facts = CheckInFacts.from(
        plan: plan,
        workouts: const [],
        library: library,
        from: DateTime(2026, 1, 5),
        to: DateTime(2026, 3, 15),
      );
      expect(facts.sessionsPlanned, 0);
      expect(facts.sessionsDone, 0);
      expect(facts.strength, isEmpty);
    });
  });
}
