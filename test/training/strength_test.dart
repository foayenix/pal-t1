import 'package:flutter_test/flutter_test.dart';
import 'package:pal_app/models/workout.dart';
import 'package:pal_app/services/training/strength.dart';

import '../helpers.dart';

ExerciseSession _session(double? kg, List<int> reps) => ExerciseSession(
  workoutId: 1,
  date: DateTime(2026),
  sets: [for (final count in reps) LoggedSet(id: 0, reps: count, weightKg: kg)],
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
    PersonalRecord? record(
      ExerciseSession now,
      List<ExerciseSession> earlier,
    ) => newRecord(exercise: bench, sets: now.sets, earlier: earlier);

    test('a first session is a baseline, not a record', () {
      expect(record(_session(60, [10]), const []), isNull);
    });

    test('a new heaviest weight counts', () {
      final result = record(_session(62.5, [6]), [
        _session(60, [10]),
      ])!;
      expect(result.kind, RecordKind.weight);
      expect(result.previous, 60);
    });

    test('more reps with the same weight counts as stronger', () {
      final result = record(_session(60, [9, 10, 8]), [
        _session(60, [9, 9]),
      ])!;
      expect(result.kind, RecordKind.strength);
      expect(result.set.reps, 10);
    });

    test('the same again is not a record', () {
      expect(
        record(_session(60, [10]), [
          _session(60, [10]),
        ]),
        isNull,
      );
    });

    test('bodyweight counts reps', () {
      final result = newRecord(
        exercise: pushUp,
        sets: _session(null, [16, 12]).sets,
        earlier: [
          _session(null, [14]),
        ],
      )!;
      expect(result.kind, RecordKind.reps);
      expect(result.previous, 14);
    });
  });

  test('a trend needs four sessions and ignores one bad day', () {
    final bench = library.exercise('barbell_bench_press')!;
    expect(
      strengthTrend(bench, [
        _session(60, [5]),
        _session(55, [5]),
      ]),
      isNull,
    );
    final trend = strengthTrend(bench, [
      _session(50, [5]), // A bad day, newest first.
      _session(66, [5]),
      _session(62, [5]),
      _session(60, [5]),
      _session(58, [5]),
    ]);
    expect(trend, closeTo(.1, .001));
  });

  test('a lighter spell after getting stuck is not a loss', () {
    final bench = library.exercise('barbell_bench_press')!;
    final trend = strengthTrend(bench, [
      _session(62, [5]), // Newest first, on the way back up.
      _session(60, [5]),
      _session(58, [5]),
      _session(66, [5]),
      _session(66, [5]),
      _session(64, [5]),
      _session(62, [5]),
      _session(60, [5]),
      _session(58, [5]),
    ]);
    expect(trend, closeTo(.1, .001));
  });

  test('but weaker for longer is', () {
    final bench = library.exercise('barbell_bench_press')!;
    final trend = strengthTrend(bench, [
      for (var i = 0; i < 4; i++) _session(54, [5]),
      for (var i = 0; i < 4; i++) _session(60, [5]),
    ]);
    expect(trend, closeTo(-.1, .001));
  });

  group('the body counts', () {
    final pullUp = library.exercise('pull_up')!;
    final assisted = library.exercise('assisted_pull_up')!;
    final plank = library.exercise('plank')!;

    test('in what moves', () {
      LoggedSet set(double? kg) => LoggedSet(id: 0, reps: 8, weightKg: kg);
      expect(movedKg(pullUp, set(null), bodyKg: 80), 80);
      expect(movedKg(pullUp, set(10), bodyKg: 80), 90);
      expect(movedKg(assisted, set(30), bodyKg: 80), 50);
      expect(movedKg(assisted, set(90), bodyKg: 80), 0);
      expect(movedKg(pullUp, set(null)), typicalBodyKg);
    });

    test('so a little extra weight is a little more strength', () {
      final trend = strengthTrend(pullUp, bodyKg: 80, [
        _session(15, [8]),
        _session(15, [8]),
        _session(5, [8]),
        _session(5, [8]),
      ]);
      // 95 kg against 85 kg, not 15 against 5.
      expect(trend, closeTo(95 / 85 - 1, .001));
    });

    test('and less help is more strength', () {
      final trend = strengthTrend(assisted, bodyKg: 80, [
        _session(20, [8]),
        _session(20, [8]),
        _session(40, [8]),
        _session(40, [8]),
      ]);
      expect(trend, closeTo(.5, .001));
    });

    test('but holding still is not lifting', () {
      expect(sessionMax(plank, _session(null, [10]).sets), isNull);
    });

    test('and records are reps with at least as much weight', () {
      PersonalRecord? record(ExerciseSession now, ExerciseSession before) =>
          newRecord(exercise: pullUp, sets: now.sets, earlier: [before]);
      final first = record(_session(5, [5]), _session(null, [10]))!;
      expect((first.kind, first.previous), (RecordKind.weight, 0));
      final more = record(_session(5, [8, 6]), _session(5, [6, 6]))!;
      expect(
        (more.kind, more.set.reps, more.previous),
        (RecordKind.reps, 8, 6),
      );
      final easier = record(_session(5, [7]), _session(10, [6]))!;
      expect((easier.kind, easier.previous), (RecordKind.reps, 6));
      expect(record(_session(5, [6]), _session(10, [6])), isNull);
    });
  });
}
