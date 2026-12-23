import 'package:flutter_test/flutter_test.dart';
import 'package:pal_app/models/workout.dart';
import 'package:pal_app/services/training/strength.dart';

import '../helpers.dart';

ExerciseSession _session(double? kg, List<int> reps) => ExerciseSession(
      workoutId: 1,
      date: DateTime(2026),
      sets: [
        for (final count in reps) LoggedSet(id: 0, reps: count, weightKg: kg),
      ],
    );

void main() {
  test('estimates a single from a set of up to 12', () {
    expect(estimatedMax(100, 1), 100);
    expect(estimatedMax(60, 10), closeTo(80, .01));
    expect(estimatedMax(60, 13), isNull);
    expect(estimatedMax(0, 10), isNull);
  });

  group('records', () {
    final bench = library.exercise('barbell_bench_press')!;
    final pushUp = library.exercise('push_up')!;
    PersonalRecord? record(ExerciseSession now, List<ExerciseSession> earlier) =>
        newRecord(exercise: bench, sets: now.sets, earlier: earlier);

    test('a first session is a baseline, not a record', () {
      expect(record(_session(60, [10]), const []), isNull);
    });

    test('a new heaviest weight counts', () {
      final result = record(_session(62.5, [6]), [_session(60, [10])])!;
      expect(result.kind, RecordKind.weight);
      expect(result.previous, 60);
    });

    test('more reps with the same weight counts as stronger', () {
      final result = record(_session(60, [9, 10, 8]), [_session(60, [9, 9])])!;
      expect(result.kind, RecordKind.strength);
      expect(result.set.reps, 10);
    });

    test('the same again is not a record', () {
      expect(record(_session(60, [10]), [_session(60, [10])]), isNull);
    });

    test('bodyweight counts reps', () {
      final result = newRecord(
        exercise: pushUp,
        sets: _session(null, [16, 12]).sets,
        earlier: [_session(null, [14])],
      )!;
      expect(result.kind, RecordKind.reps);
      expect(result.previous, 14);
    });
  });

  test('a trend needs four sessions and ignores one bad day', () {
    expect(strengthTrend([_session(60, [5]), _session(55, [5])]), isNull);
    final trend = strengthTrend([
      _session(50, [5]), // A bad day, newest first.
      _session(66, [5]),
      _session(62, [5]),
      _session(60, [5]),
      _session(58, [5]),
    ]);
    expect(trend, closeTo(.1, .001));
  });
}
