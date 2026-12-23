import 'package:flutter_test/flutter_test.dart';
import 'package:pal_app/models/workout.dart';
import 'package:pal_app/services/training/lifts.dart';

import '../helpers.dart';

Workout _workout(int day, Map<String, List<(double?, int)>> exercises) =>
    Workout(
      id: day,
      name: 'Day',
      startedAt: DateTime(2026, 5, day),
      exercises: [
        for (final entry in exercises.entries)
          WorkoutExercise(
            id: day * 10,
            exerciseId: entry.key,
            target: target(),
            sets: [
              for (final (i, (kg, reps)) in entry.value.indexed)
                LoggedSet(
                  id: i,
                  reps: reps,
                  weightKg: kg,
                  doneAt: DateTime(2026, 5, day),
                ),
            ],
          ),
      ],
    );

void main() {
  test('groups sessions by exercise, the last one done first', () {
    final lifts = liftProgress([
      _workout(8, {
        'barbell_curl': [(25, 8)],
      }),
      _workout(5, {
        'barbell_bench_press': [(60, 8)],
      }),
      _workout(1, {
        'barbell_curl': [(20, 8)],
        'something_removed': [(1, 1)],
      }),
    ], library);
    expect(lifts.map((lift) => lift.exercise.id), [
      'barbell_curl',
      'barbell_bench_press',
    ]);
    final curl = lifts.first;
    expect(curl.sessions.map((session) => session.workoutId), [8, 1]);
    expect(curl.estimated, isTrue);
    expect(curl.values.first, lessThan(curl.values.last));
    expect(curl.change, isNull, reason: 'two sessions say too little');
  });

  test('counts reps until weight is added, then estimates', () {
    List<LiftProgress> after(double? kg) => liftProgress(
      [
        _workout(9, {
          'pull_up': [(kg, 6), (null, 9)],
        }),
        _workout(6, {
          'pull_up': [(null, 10)],
        }),
        _workout(3, {
          'pull_up': [(null, 8)],
        }),
        _workout(1, {
          'pull_up': [(null, 7)],
        }),
      ],
      library,
      bodyKg: 80,
    );
    final plain = after(null).single;
    expect(plain.estimated, isFalse);
    expect(plain.values, [7, 8, 10, 9]);
    expect(plain.change, isNull);
    final loaded = after(10).single;
    expect(loaded.estimated, isTrue);
    expect(loaded.values.first, closeTo(80 * (1 + 7 / 30), .01));
    // 90 kg for 6 against 80 kg for 8.
    expect(loaded.change, closeTo(90 * 1.2 / (80 * (1 + 8 / 30)) - 1, .001));
    expect(loaded.best.weightKg, 10);
  });

  test('time gets compared as time', () {
    final plank = liftProgress([
      _workout(2, {
        'plank': [(null, 45), (null, 60)],
      }),
      _workout(1, {
        'plank': [(null, 30)],
      }),
    ], library).single;
    expect(plank.estimated, isFalse);
    expect(plank.values, [30, 60]);
    expect(plank.best.reps, 60);
  });
}
