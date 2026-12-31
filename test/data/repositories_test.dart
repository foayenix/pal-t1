import 'package:flutter_test/flutter_test.dart';
import 'package:pal_app/models/check_in.dart';
import 'package:pal_app/models/exercise.dart';
import 'package:pal_app/models/muscle.dart';
import 'package:pal_app/models/photo.dart';
import 'package:pal_app/models/profile.dart';
import 'package:pal_app/models/workout.dart';
import 'package:pal_app/repositories/plan_repository.dart';
import 'package:pal_app/repositories/progress_repository.dart';
import 'package:pal_app/repositories/settings_repository.dart';
import 'package:pal_app/repositories/workout_repository.dart';
import 'package:pal_app/services/training/plan_builder.dart';
import 'package:pal_app/services/training/week_templates.dart';
import 'package:sqflite/sqflite.dart';

import '../helpers.dart';

void main() {
  late Database db;
  final now = DateTime(2026, 3, 2, 18);

  setUp(() async => db = await openTestDatabase());
  tearDown(() => db.close());

  test('the profile comes back exactly as it was saved', () async {
    final settings = SettingsRepository(db);
    expect((await settings.loadProfile()).onboarded, isFalse);
    final profile = Profile(
      goal: Goal.strength,
      experience: Experience.experienced,
      unit: WeightUnit.lb,
      access: GymAccess.home,
      equipment: const {'dumbbells', 'barbell'},
      minutes: 45,
      figure: BodyFigure.female,
      appearance: AppearanceMode.dark,
      steps: const {LoadType.barbell: 1.25},
      restTimer: false,
      onboarded: true,
      scanConsentAt: now,
    );
    await settings.saveProfile(profile);
    expect((await settings.loadProfile()).toJson(), profile.toJson());
  });

  test('the install id is random but stays the same', () async {
    final settings = SettingsRepository(db);
    final id = await settings.installId();
    expect(id, matches(RegExp(r'^[0-9a-f]{32}$')));
    expect(await settings.installId(), id);
  });

  test(
    'a new plan replaces the old one, edits stay on the current one',
    () async {
      final plans = PlanRepository(db);
      final builder = PlanBuilder(library: library, profile: gymProfile);
      final first = builder.build(
        templatesFor(3).first.on(defaultWeekdays(3)),
        now: now,
      );
      final second = builder.build(
        templatesFor(4).first.on(defaultWeekdays(4)),
        now: now,
      );
      expect(await plans.active(), isNull);
      await plans.replace(first);
      await plans.replace(second);
      expect((await plans.active())!.toJson(), second.toJson());
      final edited = second.withDay(
        second.days.first.copyWith(items: second.days.first.items.sublist(1)),
      );
      await plans.update(edited);
      expect((await plans.active())!.toJson(), edited.toJson());
      expect(await db.query('plans'), hasLength(2));
    },
  );

  group('a workout', () {
    late WorkoutRepository workouts;

    setUp(() => workouts = WorkoutRepository(db));

    Future<int> start({DateTime? at, String day = 'd1'}) => workouts.start(
      name: 'Back + Arms',
      planDayId: day,
      now: at ?? now,
      exercises: [
        ('lat_pulldown', target(kg: 50, aim: 8)),
        ('dumbbell_curl', target(sets: 2)),
      ],
    );

    Future<void> finishAll(int id, DateTime at) async {
      for (final exercise in (await workouts.byId(id))!.exercises) {
        for (final set in exercise.sets) {
          await workouts.saveSet(
            LoggedSet(
              id: set.id,
              reps: set.reps,
              weightKg: set.weightKg ?? 10,
              doneAt: at,
            ),
          );
        }
      }
      await workouts.finish(id, at.add(const Duration(hours: 1)));
    }

    test('starts with the planned sets filled in', () async {
      await start();
      final workout = (await workouts.active())!;
      expect(workout.exercises.map((e) => e.exerciseId), [
        'lat_pulldown',
        'dumbbell_curl',
      ]);
      final pulldown = workout.exercises.first;
      expect(pulldown.sets, hasLength(3));
      expect(pulldown.sets.first.weightKg, 50);
      expect(pulldown.sets.first.reps, 8);
      expect(pulldown.sets.first.done, isFalse);
    });

    test('a changed weight carries over to the sets still to do', () async {
      await start();
      final sets = (await workouts.active())!.exercises.first.sets;
      final id = (await workouts.active())!.exercises.first.id;
      await workouts.saveSet(
        LoggedSet(id: sets[1].id, reps: 9, weightKg: 55, doneAt: now),
      );
      await workouts.applyWeight(id, 55, sets[1].id);
      final after = (await workouts.active())!.exercises.first.sets;
      expect(after.map((s) => s.weightKg), [50, 55, 55]);
      expect(after[1].reps, 9);
    });

    test('keeps only what was done when it is finished', () async {
      final id = await start();
      final first = (await workouts.active())!.exercises.first;
      await workouts.saveSet(
        LoggedSet(id: first.sets.first.id, reps: 8, weightKg: 50, doneAt: now),
      );
      await workouts.finish(id, now.add(const Duration(minutes: 40)));
      expect(await workouts.active(), isNull);
      final saved = (await workouts.finished()).single;
      expect(saved.exercises.single.sets, hasLength(1));
      expect(saved.duration, const Duration(minutes: 40));
    });

    test(
      'sets can be added, warm-ups go first, removed ones are gone',
      () async {
        await start();
        final exercise = (await workouts.active())!.exercises.first;
        await workouts.addSet(exercise.id, exercise.target);
        await workouts.addWarmup(exercise.id, 25, 10);
        var sets = (await workouts.active())!.exercises.first.sets;
        expect(sets.map((s) => s.warmup), [true, false, false, false, false]);
        expect(sets.first.weightKg, 25);
        expect(sets.last.weightKg, 50);
        await workouts.removeSet(sets.last.id);
        sets = (await workouts.active())!.exercises.first.sets;
        expect(sets, hasLength(4));
      },
    );

    test('an exercise can be swapped, added and removed', () async {
      final id = await start();
      var exercises = (await workouts.active())!.exercises;
      await workouts.replaceExercise(
        exercises.first.id,
        'machine_row',
        target(sets: 4, kg: 40),
      );
      await workouts.addExercise(id, 'face_pull', target(sets: 2));
      await workouts.removeExercise(exercises.last.id);
      exercises = (await workouts.active())!.exercises;
      expect(exercises.map((e) => e.exerciseId), ['machine_row', 'face_pull']);
      expect(exercises.first.sets, hasLength(4));
      expect(await db.query('sets'), hasLength(6));
    });

    test('history per exercise is newest first and skips warm-ups', () async {
      final first = await start(at: now);
      await finishAll(first, now);
      final second = await start(
        at: now.add(const Duration(days: 3)),
        day: 'd2',
      );
      final exercise = (await workouts.active())!.exercises.first;
      await workouts.addWarmup(exercise.id, 25, 10);
      await workouts.setEffort(exercise.id, Effort.easy);
      await finishAll(second, now.add(const Duration(days: 3)));
      final sessions = await workouts.sessions('lat_pulldown');
      expect(sessions.map((s) => s.workoutId), [second, first]);
      expect(sessions.first.effort, Effort.easy);
      expect(sessions.first.sets, hasLength(3));
      expect(sessions.first.plannedSets, 3);
      expect(
        await workouts.sessions('lat_pulldown', before: second),
        hasLength(1),
      );
      expect(await workouts.lastPlanDay(), 'd2');
    });

    test('deleting one removes its sets too', () async {
      final id = await start();
      await workouts.delete(id);
      expect(await db.query('sets'), isEmpty);
      expect(await db.query('workout_exercises'), isEmpty);
    });
  });

  group('progress', () {
    late ProgressRepository progress;

    setUp(() => progress = ProgressRepository(db));

    test('photos are listed newest first', () async {
      await progress.addPhoto(
        takenAt: now,
        pose: Pose.front,
        file: '1_front.jpg',
      );
      final id = await progress.addPhoto(
        takenAt: now.add(const Duration(days: 30)),
        pose: Pose.back,
        file: '2_back.jpg',
      );
      expect((await progress.photos()).map((p) => p.pose), [
        Pose.back,
        Pose.front,
      ]);
      await progress.deletePhoto(id);
      expect(await progress.photos(), hasLength(1));
    });

    test('one body weight per day', () async {
      await progress.saveWeight(now, 80);
      await progress.saveWeight(now.add(const Duration(hours: 2)), 79.5);
      await progress.saveWeight(now.add(const Duration(days: 1)), 79);
      expect((await progress.weights()).map((w) => w.kg), [79.5, 79]);
    });

    test(
      'a check-in keeps its answers and the state of its proposals',
      () async {
        const proposal = PlanProposal(
          dayId: 'd1',
          exerciseId: 'dumbbell_curl',
          fromSets: 3,
          toSets: 5,
          group: MuscleGroup.arms,
          why: 'Because.',
        );
        final id = await progress.addCheckIn(
          CheckIn(
            id: 0,
            createdAt: now,
            fromDate: now.subtract(const Duration(days: 84)),
            toDate: now,
            changes: const {MuscleGroup.arms: Change.same},
            notes: const ['One', 'Two'],
            proposals: const [proposal],
            usedAi: true,
          ),
        );
        await progress.saveProposals(id, [
          proposal.withStatus(ProposalStatus.accepted),
        ]);
        final saved = (await progress.checkIns()).single;
        expect(saved.changes, {MuscleGroup.arms: Change.same});
        expect(saved.notes, ['One', 'Two']);
        expect(saved.proposals.single.status, ProposalStatus.accepted);
        expect(saved.usedAi, isTrue);
      },
    );

    test('recent scans list each machine once', () async {
      await progress.addScan('leg_press', now);
      await progress.addScan(
        'cable_machine',
        now.add(const Duration(minutes: 1)),
      );
      await progress.addScan('leg_press', now.add(const Duration(minutes: 2)));
      expect(await progress.recentScans(), ['leg_press', 'cable_machine']);
    });
  });
}
