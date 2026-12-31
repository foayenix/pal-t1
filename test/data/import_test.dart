import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pal_app/models/profile.dart';
import 'package:pal_app/repositories/app_database.dart';
import 'package:pal_app/repositories/workout_repository.dart';
import 'package:pal_app/services/import/csv.dart';
import 'package:pal_app/services/import/exercise_names.dart';
import 'package:pal_app/services/import/past_workouts.dart';
import 'package:pal_app/services/import/workout_file.dart';
import 'package:sqflite/sqflite.dart' show Sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers.dart';

OldLog read(String text) => readWorkoutFile(utf8.encode(text));

const strong = '''
Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,Notes,Workout Notes,RPE
2025-01-06 18:02:11,"Push, heavy",1h 5m,"Bench Press (Barbell)",W,20,10,0,0,"","",
2025-01-06 18:02:11,"Push, heavy",1h 5m,"Bench Press (Barbell)",1,80,8,0,0,"felt ""ok""
second line","",8
2025-01-06 18:02:11,"Push, heavy",1h 5m,"Bench Press (Barbell)",Rest Timer,0,0,0,120,"","",
2025-01-06 18:02:11,"Push, heavy",1h 5m,"Bench Press (Barbell)",2,80,7,0,0,"","",
2025-01-06 18:02:11,"Push, heavy",1h 5m,"Plank",1,0,0,0,75,"","",
2025-01-06 18:02:11,"Push, heavy",1h 5m,"My Own Thing",1,10,10,0,0,"","",
2025-01-08 07:00:00,Legs,44m,"Squat (Barbell)",1,100,5,0,0,"","",
''';

const strongNew = '''
Workout #;Date;Workout Name;Duration (sec);Exercise Name;Set Order;Weight (kg);Reps;RPE;Distance (meters);Seconds;Notes;Workout Notes
1;2026-02-01 10:00:00;Pull;3900;Pull Up (Assisted);1;"25,5";8;;;0;;
1;2026-02-01 10:00:00;Pull;3900;Pull Up;1;0;6;;;0;;
''';

const hevy = '''
"title","start_time","end_time","description","exercise_title","superset_id","exercise_notes","set_index","set_type","weight_lbs","reps","distance_miles","duration_seconds","rpe"
"Upper","22 Dec 2025, 08:00","22 Dec 2025, 09:10","","Lateral Raise (Dumbbell)",,"",0,"warmup",10,15,,,
"Upper","22 Dec 2025, 08:00","22 Dec 2025, 09:10","","Lateral Raise (Dumbbell)",,"",1,"normal",20,12,,,
"Upper","22 Dec 2025, 08:00","22 Dec 2025, 09:10","","Treadmill",,"",0,"normal",,,1.5,900,
"Old","Jan 5, 2026, 6:30 PM","Jan 5, 2026, 7:00 PM","","Deadlift (Barbell)",,"",0,"failure",315,3,,,
''';

const fitNotes = '''
Date,Exercise,Category,Weight,Weight Unit,Reps,Distance,Distance Unit,Time,Comment
2024-05-01,Flat Barbell Bench Press,Chest,60.0,kgs,10,,,,
2024-05-01,Plank,Abs,,,,,,0:01:30,
2024-05-03,Barbell Squat,Legs,90.0,kgs,5,,,,
''';

void main() {
  final names = ExerciseNames(library);

  List<PastWorkout> convert(
    OldLog log, {
    WeightUnit unit = WeightUnit.kg,
    bool both = false,
  }) => pastWorkouts(
    log,
    match: {for (final name in log.exercises.keys) name: names.find(name)},
    unit: unit,
    bothDumbbells: both,
  );

  group('the file', () {
    test('from Strong', () {
      final log = read(strong);
      expect(log.app, GymApp.strong);
      expect(log.needsUnit, isTrue);
      expect(log.unreadable, 0);
      expect(log.workouts.map((w) => w.name), ['Push, heavy', 'Legs']);
      final push = log.workouts.first;
      expect(push.startedAt, DateTime(2025, 1, 6, 18, 2, 11));
      expect(push.finishedAt.difference(push.startedAt).inMinutes, 65);
      expect(log.exercises, {
        'Bench Press (Barbell)': 3,
        'Plank': 1,
        'My Own Thing': 1,
        'Squat (Barbell)': 1,
      });

      final [first, second] = convert(log, unit: WeightUnit.lb);
      final (bench, sets) = first.exercises.first;
      expect(bench, 'barbell_bench_press');
      expect(sets.map((s) => (s.reps, s.warmup)), [
        (10, true),
        (8, false),
        (7, false),
      ]);
      expect(sets[1].weightKg, closeTo(36.287, .001));
      expect(first.exercises[1].$1, 'plank');
      expect(first.exercises[1].$2.single, (
        weightKg: null,
        reps: 75,
        warmup: false,
      ));
      expect(first.exercises, hasLength(2));
      expect(second.exercises.single.$1, 'barbell_back_squat');
    });

    test('from a newer Strong, with semicolons and commas', () {
      final log = read('\uFEFF${strongNew.replaceAll('\n', '\r\n')}');
      expect(log.app, GymApp.strong);
      expect(log.needsUnit, isFalse);
      final workout = convert(log).single;
      expect(workout.finishedAt.difference(workout.startedAt).inMinutes, 65);
      expect(workout.exercises.first.$1, 'assisted_pull_up');
      expect(workout.exercises.first.$2.single.weightKg, 25.5);
      expect(workout.exercises.last.$1, 'pull_up');
      expect(workout.exercises.last.$2.single.weightKg, isNull);
    });

    test('from Hevy, in pounds', () {
      final log = read(hevy);
      expect(log.app, GymApp.hevy);
      expect(log.needsUnit, isFalse);
      final [upper, old] = convert(log, both: true);
      expect(upper.startedAt, DateTime(2025, 12, 22, 8));
      expect(upper.finishedAt, DateTime(2025, 12, 22, 9, 10));
      final (_, raises) = upper.exercises.first;
      expect(raises.first.warmup, isTrue);
      expect(raises.last.weightKg, closeTo(10 * .45359237, .001));
      expect(upper.exercises.last.$1, 'treadmill_walk');
      expect(upper.exercises.last.$2.single.reps, 15);
      expect(old.startedAt, DateTime(2026, 1, 5, 18, 30));
      // Only dumbbells come in twos.
      expect(old.exercises.single.$2.single.weightKg, closeTo(142.88, .01));
    });

    test('from FitNotes, which knows no time', () {
      final log = read(fitNotes);
      expect(log.app, GymApp.fitNotes);
      expect(log.needsUnit, isFalse);
      final [first, second] = convert(log);
      expect(first.startedAt, DateTime(2024, 5, 1, 12));
      expect(first.finishedAt, first.startedAt);
      expect(first.exercises.map((e) => e.$1), [
        'barbell_bench_press',
        'plank',
      ]);
      expect(first.exercises.last.$2.single.reps, 90);
      expect(second.exercises.single.$1, 'barbell_back_squat');
    });

    test('that is something else says so', () {
      for (final bytes in [
        Uint8List(0),
        utf8.encode('hello'),
        utf8.encode('Name,Price\nMilk,2'),
        Uint8List.fromList([0x50, 0x4b, 3, 4, 0xff, 0xfe, 0]),
        utf8.encode('Date,Exercise\n'),
        utf8.encode('Date,Exercise,Reps\n03/04/2025,Squat,5'),
      ]) {
        expect(() => readWorkoutFile(bytes), throwsA(isA<UnreadableLog>()));
      }
    });
  });

  test('fields with quotes, line breaks and gaps', () {
    expect(readCsv('a,"b ""c"", d",\n\n"x\ny",,z'), [
      ['a', 'b "c", d', ''],
      ['x\ny', '', 'z'],
    ]);
  });

  test('dates', () {
    expect(readDate('2025-12-02'), DateTime(2025, 12, 2, 12));
    expect(readDate('2025-12-02T06:05:04'), DateTime(2025, 12, 2, 6, 5, 4));
    expect(readDate('2 December 2025, 0:15'), DateTime(2025, 12, 2, 0, 15));
    expect(
      readDate('Dec 2, 2025, 12:15\u202FAM'),
      DateTime(2025, 12, 2, 0, 15),
    );
    expect(readDate('Dec 2, 2025, 12:15 PM'), DateTime(2025, 12, 2, 12, 15));
    for (final text in [
      '',
      '3/4/2025',
      '2025-02-30',
      '2 Foo 2025',
      '2025-13-01',
    ]) {
      expect(readDate(text), isNull, reason: text);
    }
  });

  group('names', () {
    test('of every exercise in PAL are found', () {
      for (final exercise in library.exercises) {
        expect(names.find(exercise.name), exercise, reason: exercise.name);
      }
    });

    test('as Strong, Hevy and FitNotes write them', () {
      const expected = {
        'Bench Press (Barbell)': 'barbell_bench_press',
        'Bench Press (Dumbbell)': 'dumbbell_bench_press',
        'Bench Press (Smith Machine)': 'smith_bench_press',
        'Incline Bench Press (Barbell)': 'incline_barbell_bench_press',
        'Overhead Press (Barbell)': 'barbell_overhead_press',
        'Shoulder Press (Dumbbell)': 'dumbbell_shoulder_press',
        'Lateral Raise (Dumbbell)': 'dumbbell_lateral_raise',
        'Pull Up': 'pull_up',
        'Pull-Up': 'pull_up',
        'Lat Pulldown (Cable)': 'lat_pulldown',
        'Lat Pull Down': 'lat_pulldown',
        'Bicep Curl (Barbell)': 'barbell_curl',
        'Hammer Curl (Dumbbell)': 'hammer_curl',
        'Triceps Pushdown (Cable - Straight Bar)': 'triceps_pushdown',
        'Leg Extension (Machine)': 'leg_extension',
        'Romanian Deadlift (Dumbbell)': 'dumbbell_romanian_deadlift',
        'Shrug (Dumbbell)': 'dumbbell_shrug',
        'Hip Thrust (Barbell)': 'barbell_hip_thrust',
        'T Bar Row': 't_bar_row',
        "Farmer's Walk": 'farmers_carry',
        'Skullcrusher (Barbell)': 'skull_crusher',
        'Bulgarian Split Squat': 'bulgarian_split_squat',
      };
      for (final MapEntry(key: name, value: id) in expected.entries) {
        expect(names.find(name)?.id, id, reason: name);
      }
    });

    test('of other lifts are not guessed', () {
      for (final name in [
        'Sumo Deadlift (Barbell)',
        'Incline Chest Fly (Dumbbell)',
        'Hammer Curl (Cable)',
        'Preacher Curl (Dumbbell)',
        'Lat Pulldown - Underhand (Cable)',
        'Arnold Press (Dumbbell)',
        'Decline Bench Press (Barbell)',
        'Bench Press (Cable)',
        'Skullcrusher (Dumbbell)',
        'Overhead Press (Smith Machine)',
        '',
      ]) {
        expect(names.find(name), isNull, reason: name);
      }
    });
  });

  group('the log', () {
    test('takes each workout once, and gives them back', () async {
      final db = await openTestDatabase();
      final log = WorkoutRepository(db);
      final own = await log.start(
        name: 'Mine',
        planDayId: 'a',
        now: DateTime(2025, 1, 8, 7, 0, 30),
        exercises: [('plank', target(kg: null))],
      );
      for (final set in (await log.active())!.exercises.single.sets) {
        await log.saveSet(set.withDoneAt(DateTime(2025, 1, 8, 7, 5)));
      }
      await log.finish(own, DateTime(2025, 1, 8, 7, 40));

      final old = convert(read(strong));
      expect(await log.countKnown(old), 1);
      expect(await log.addPast(old, GymApp.strong), 1);
      expect(await log.addPast(old, GymApp.strong), 0);
      expect(await log.countPast(), 1);
      expect(await log.lastPlanDay(), 'a');

      final [mine, push] = await log.finished();
      expect(mine.name, 'Mine');
      expect(push.name, 'Push, heavy');
      expect(push.duration.inMinutes, 65);
      final bench = push.exercises.first;
      expect(bench.workingSets.map((set) => set.reps), [8, 7]);
      expect(bench.target.sets, 2);
      final session = (await log.sessions('barbell_bench_press')).single;
      expect(session.plannedSets, 2);
      expect(session.sets.first.weightKg, 80);

      await log.removePast();
      expect((await log.finished()).map((w) => w.name), ['Mine']);
      expect(
        Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM sets')),
        3,
      );
    });

    test('takes ten years of training', () async {
      final log = WorkoutRepository(await openTestDatabase());
      final start = DateTime(2016, 1, 1, 18);
      final sets = [
        for (var i = 0; i < 4; i++) (weightKg: 60.0, reps: 8, warmup: false),
      ];
      final years = [
        for (var i = 0; i < 1600; i++)
          PastWorkout(
            name: 'Day $i',
            startedAt: start.add(Duration(days: i * 2)),
            finishedAt: start.add(Duration(days: i * 2, hours: 1)),
            exercises: [
              for (final exercise in library.exercises.take(5))
                (exercise.id, sets),
            ],
          ),
      ];
      expect(await log.addPast(years, GymApp.hevy), 1600);
      final watch = Stopwatch()..start();
      final all = await log.finished();
      printOnFailure('${watch.elapsedMilliseconds} ms');
      expect(all, hasLength(1600));
      expect(all.every((workout) => workout.setsDone == 20), isTrue);
      expect(watch.elapsed, lessThan(const Duration(seconds: 3)));
    });
  });

  test('a phone with the first version keeps its log', () async {
    sqfliteFfiInit();
    final factory = createDatabaseFactoryFfi(noIsolate: true);
    final folder = await Directory.systemTemp.createTemp('pal_old');
    addTearDown(() => folder.delete(recursive: true));
    final path = '${folder.path}/pal.db';
    final old = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) => db.execute(
          'CREATE TABLE workouts (id INTEGER PRIMARY KEY, name TEXT NOT NULL, '
          'plan_day TEXT, started_at INTEGER NOT NULL, finished_at INTEGER)',
        ),
      ),
    );
    await old.insert('workouts', {'name': 'Before', 'started_at': 1});
    await old.close();
    final db = await openAppDatabase(path, factory: factory);
    final row = (await db.query('workouts')).single;
    expect((row['name'], row['source']), ('Before', null));
    await db.close();
  });
}
