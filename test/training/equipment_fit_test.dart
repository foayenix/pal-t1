import 'package:flutter_test/flutter_test.dart';
import 'package:pal_app/models/muscle.dart';
import 'package:pal_app/models/plan.dart';
import 'package:pal_app/models/workout.dart';
import 'package:pal_app/services/training/equipment_fit.dart';

import '../helpers.dart';

PlanItem _item(String id) =>
    PlanItem(exerciseId: id, sets: 3, repMin: 8, repMax: 12, rest: 120);

final _back = PlanDay(
  id: 'back',
  weekday: 2,
  groups: const [MuscleGroup.back, MuscleGroup.arms],
  items: [_item('lat_pulldown'), _item('seated_cable_row'), _item('barbell_curl')],
);

final _legs = PlanDay(
  id: 'legs',
  weekday: 4,
  groups: const [MuscleGroup.legs],
  items: [_item('barbell_back_squat')],
);

final _plan = Plan(createdAt: DateTime(2026), days: [_back, _legs]);

EquipmentFit _fit(String exerciseId, {Workout? active, PlanDay? day}) => fitOf(
      library.exercise(exerciseId)!,
      library: library,
      plan: _plan,
      day: day ?? _back,
      active: active,
    );

/// A running back workout with one finished set of [done].
Workout _running({String? done}) => Workout(
      id: 1,
      name: 'Back + Arms',
      planDayId: 'back',
      startedAt: DateTime(2026, 3, 3),
      exercises: [
        for (final (i, item) in _back.items.indexed)
          WorkoutExercise(
            id: i,
            exerciseId: item.exerciseId,
            target: target(),
            sets: [
              LoggedSet(
                id: i,
                reps: 8,
                weightKg: 40,
                doneAt: item.exerciseId == done ? DateTime(2026, 3, 3) : null,
              ),
            ],
          ),
      ],
    );

void main() {
  test('the library has the exercises these tests use', () {
    for (final id in [
      'lat_pulldown',
      'seated_cable_row',
      'barbell_curl',
      'barbell_back_squat',
      'pull_up',
      'leg_press',
      'barbell_bench_press',
    ]) {
      expect(library.exercise(id), isNotNull, reason: id);
    }
  });

  group('before a workout', () {
    test('an exercise of the next day is planned, with its sets', () {
      final fit = _fit('lat_pulldown');
      expect(fit.fit, Fit.planned);
      expect(fit.day, _back);
      expect(fit.item!.repMax, 12);
    });

    test('one for the same area suits it and says what it could replace', () {
      final fit = _fit('pull_up');
      expect(fit.fit, Fit.suits);
      expect(fit.instead!.id, 'lat_pulldown');
    });

    test('one for another day points at that day', () {
      expect(_fit('barbell_back_squat').fit, Fit.otherDay);
      expect(_fit('barbell_back_squat').day, _legs);
      expect(_fit('leg_press').fit, Fit.otherArea);
      expect(_fit('leg_press').day, _legs);
    });

    test('nothing in the plan trains the chest', () {
      expect(_fit('barbell_bench_press').fit, Fit.nowhere);
    });

    test('cardio always fits and replaces nothing', () {
      final cardio =
          library.exercises.firstWhere((exercise) => exercise.isCardio);
      final fit = _fit(cardio.id);
      expect(fit.fit, Fit.suits);
      expect(fit.instead, isNull);
    });
  });

  group('during a workout', () {
    test('an exercise in it is on now', () {
      final fit = _fit('lat_pulldown', active: _running());
      expect(fit.fit, Fit.now);
      expect(fit.item, isNotNull);
    });

    test('an exercise with finished sets is not offered for a swap', () {
      expect(_fit('pull_up', active: _running()).instead!.id, 'lat_pulldown');
      expect(
        _fit('pull_up', active: _running(done: 'lat_pulldown')).instead?.id,
        isNot('lat_pulldown'),
      );
    });

    test('an open workout fits what it holds already', () {
      final open = Workout(
        id: 2,
        name: 'Open workout',
        planDayId: null,
        startedAt: DateTime(2026, 3, 3),
        exercises: const [],
      );
      final fit = fitOf(
        library.exercise('leg_press')!,
        library: library,
        plan: _plan,
        day: null,
        active: open,
      );
      expect(fit.fit, Fit.otherArea);
      expect(fit.day, _legs);
    });
  });
}
