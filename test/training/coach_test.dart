import 'package:flutter_test/flutter_test.dart';
import 'package:pal_app/models/muscle.dart';
import 'package:pal_app/models/plan.dart';
import 'package:pal_app/models/workout.dart';
import 'package:pal_app/services/training/coach.dart';
import 'package:pal_app/services/training/plan_builder.dart';

import '../helpers.dart';

const bench = 'barbell_bench_press';

/// A Monday.
final today = DateTime(2027, 3, 8);

/// Mondays and Thursdays, bench press on the first.
Plan plan({int age = 200}) => Plan(
  createdAt: today.subtract(Duration(days: age)),
  days: const [
    PlanDay(
      id: 'a',
      weekday: 1,
      groups: [MuscleGroup.chest],
      items: [
        PlanItem(exerciseId: bench, sets: 3, repMin: 6, repMax: 10, rest: 120),
      ],
    ),
    PlanDay(id: 'b', weekday: 4, groups: [MuscleGroup.legs], items: []),
  ],
);

var _id = 0;

Workout workout(
  int daysAgo, {
  double kg = 60,
  int reps = 8,
  Effort? effort = Effort.right,
}) {
  final at = DateTime(today.year, today.month, today.day - daysAgo, 18);
  return Workout(
    id: ++_id,
    name: 'Day',
    startedAt: at,
    finishedAt: at,
    exercises: [
      WorkoutExercise(
        id: _id,
        exerciseId: bench,
        target: target(),
        effort: effort,
        sets: [
          for (var i = 0; i < 3; i++)
            LoggedSet(id: i, reps: reps, weightKg: kg, doneAt: at),
        ],
      ),
    ],
  );
}

/// Something else on Thursdays, so that the plan gets done.
List<Workout> withThursdays(List<Workout> mondays) => [
  ...mondays,
  for (var ago = 4; ago < 40; ago += 7)
    Workout(
      id: ++_id,
      name: 'Legs',
      startedAt: DateTime(today.year, today.month, today.day - ago, 18),
      exercises: const [],
    ),
]..sort((a, b) => b.startedAt.compareTo(a.startedAt));

CoachNote? note(
  List<Workout> workouts, {
  Plan? on,
  List<(String, Target)> next = const [],
  Set<String> quiet = const {},
}) => Coach(
  plan: on ?? plan(),
  library: library,
  workouts: workouts,
  now: today,
  today: next,
).note(quiet: quiet);

void main() {
  test('says nothing to someone who has not started', () {
    expect(note(const []), isNull);
  });

  test('notices two missed days, not one', () {
    // Last Thursday: today is the next day of the plan.
    expect(note([workout(4)], on: plan(age: 10)), isNull);
    // Last Monday: Thursday was missed.
    expect(note([workout(7)], on: plan(age: 10)), isNull);
    final away = note([workout(11)], on: plan(age: 12))!;
    expect(away.topic, CoachTopic.away);
    expect(away.title, '11 days without a workout');
    expect(away.text, contains('two exercises'));
    expect(note([workout(16)])!.text, contains('lighter on purpose'));
    expect(note([workout(11)], on: plan(age: 12), quiet: {'away'}), isNull);
  });

  test('does not count days from before the plan', () {
    // An old log from another app, and a plan from today.
    expect(note([workout(60)], on: plan(age: 0)), isNull);
    expect(note([workout(60)], on: plan(age: 4)), isNull);
  });

  test('explains a lighter week', () {
    Target because(TargetReason reason) => Target(
      sets: 3,
      repMin: 6,
      repMax: 10,
      aim: 6,
      rest: 120,
      reason: reason,
      why: '',
    );
    final found = note(
      [workout(4)],
      on: plan(age: 10),
      next: [(bench, because(TargetReason.plateau))],
    )!;
    expect(found.topic, CoachTopic.lighter);
    expect(found.title, 'Barbell Bench Press is lighter this time');
    expect(
      note(
        [workout(4)],
        on: plan(age: 10),
        next: [
          (bench, because(TargetReason.backOff)),
          ('lat_pulldown', because(TargetReason.plateau)),
        ],
      )!.title,
      '2 lifts are lighter this time',
    );
    expect(
      note(
        [workout(4)],
        on: plan(age: 10),
        next: [(bench, because(TargetReason.addReps))],
      ),
      isNull,
    );
  });

  group('a lift that stands still', () {
    /// Eight Mondays at one weight, the best of them eight weeks ago.
    List<Workout> still({Effort effort = Effort.right}) => [
      for (var ago = 7; ago <= 56; ago += 7)
        workout(ago, reps: ago == 56 ? 9 : 8, effort: effort),
    ];

    test('gets a trade when the person did their part', () {
      final found = note(withThursdays(still()))!;
      expect(found.topic, CoachTopic.stuck);
      expect(found.title, 'Barbell Bench Press has not moved for 7 weeks');
      expect(found.dayId, 'a');
      expect(found.key, 'stuck:$bench');
      expect(note(withThursdays(still()), quiet: {'stuck:$bench'}), isNull);
    });

    test('does not claim that a new plan was done', () {
      final found = note(withThursdays(still()), on: plan(age: 3))!;
      expect(found.text, startsWith('Time to change something'));
    });

    test('is about showing up first', () {
      // Away on Thursdays, so half of the plan.
      final found = note(still())!;
      expect(found.topic, CoachTopic.stuck);
      expect(found.text, startsWith('You did 4 of 8 planned workouts'));
      expect(found.dayId, isNull);
    });

    test('is about the weight when it felt easy', () {
      final found = note(withThursdays(still(effort: Effort.easy)))!;
      expect(found.text, contains('easy in 3 of the last 3'));
      expect(found.dayId, isNull);
    });

    test('is not one that still gains a rep', () {
      final moving = [
        for (var ago = 7; ago <= 56; ago += 7) workout(ago, kg: 60 - ago / 14),
      ];
      expect(note(withThursdays(moving))?.topic, isNot(CoachTopic.stuck));
    });

    test('is not one that came back from a break', () {
      final back = [
        for (var ago = 7; ago <= 28; ago += 7) workout(ago),
        for (var ago = 70; ago <= 140; ago += 7) workout(ago, kg: 80),
      ];
      expect(note(withThursdays(back))?.topic, isNot(CoachTopic.stuck));
    });
  });

  test('asks for a plan that fits', () {
    final found = note([workout(4), workout(18), workout(21)])!;
    expect(found.topic, CoachTopic.fewer);
    expect(found.title, '3 of 8 workouts in the last four weeks');
    expect(note([workout(4)], on: plan(age: 13)), isNull);
  });

  test('is glad about a best ever', () {
    final up = [
      for (var ago = 7; ago <= 56; ago += 7) workout(ago, kg: 72 - ago / 7),
    ];
    final found = note(withThursdays(up).skip(1).toList())!;
    expect(found.topic, CoachTopic.stronger);
    expect(found.title, 'Your best Barbell Bench Press so far');
    expect(found.text, contains('% stronger'));
  });

  test('leaves real plans alone until something happens', () {
    final built = PlanBuilder(library: library, profile: gymProfile).build(
      const [
        DayFocus(1, [MuscleGroup.chest]),
        DayFocus(4, [MuscleGroup.legs]),
      ],
      now: today,
    );
    expect(note([workout(4)], on: built), isNull);
  });
}
