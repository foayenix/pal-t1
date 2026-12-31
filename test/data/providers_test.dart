import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pal_app/core/widgets/body_map.dart';
import 'package:pal_app/models/check_in.dart';
import 'package:pal_app/models/muscle.dart';
import 'package:pal_app/models/privacy_text.dart';
import 'package:pal_app/models/workout.dart';
import 'package:pal_app/providers/providers.dart';
import 'package:pal_app/services/pal_services.dart';
import 'package:pal_app/services/photos/photo_store.dart';
import 'package:pal_app/services/training/plan_builder.dart';
import 'package:pal_app/services/training/volume.dart';

import '../helpers.dart';

void main() {
  late DateTime now;
  late ProviderContainer container;
  late Directory folder;
  late FakeReminders phone;

  setUp(() async {
    now = DateTime(2026, 3, 2, 18); // a Monday
    folder = await Directory.systemTemp.createTemp('pal');
    final services = PalServices(
      db: await openTestDatabase(),
      library: library,
      drawings: BodyDrawings.parse(
        File('assets/data/body_map.json').readAsStringSync(),
      ),
      privacy: PrivacyText.parse(
        File('assets/data/privacy.json').readAsStringSync(),
        publisher: 'Test',
        email: 'test@example.com',
      ),
      photos: PhotoStore(Directory('${folder.path}/photos')),
      cache: Directory('${folder.path}/cache'),
      profile: gymProfile,
      reminders: phone = FakeReminders(),
      now: () => now,
    );
    container = ProviderContainer(
      overrides: [servicesProvider.overrideWithValue(services)],
      retry: (_, _) => null,
    );
    addTearDown(container.dispose);
    final trainer = container.read(trainerProvider);
    await container
        .read(planProvider.notifier)
        .replace(
          trainer.builder.build(const [
            DayFocus(1, [MuscleGroup.arms, MuscleGroup.shoulders]),
            DayFocus(2, [MuscleGroup.back, MuscleGroup.arms]),
          ], now: now),
        );
  });

  tearDown(() => folder.delete(recursive: true));

  Future<Workout> active() async {
    final workout = await container.read(activeWorkoutProvider.future);
    return workout!;
  }

  test(
    'a finished workout moves the plan on and sets the next targets',
    () async {
      final log = container.read(activeWorkoutProvider.notifier);
      final first = (await container.read(nextUpProvider.future))!;
      expect(first.day.weekday, 1);
      expect(first.inDays, 0);

      await log.start(first.day);
      expect(
        workoutSets((await active()).exercises, library),
        plannedSets(first.day.items, library),
        reason: 'the drawing on Today stays the same once it starts',
      );
      final exercise = (await active()).exercises.firstWhere(
        (e) => library.exercise(e.exerciseId)!.usesWeight,
      );
      await log.changeWeight(exercise, exercise.sets.first, 40);
      for (final set
          in (await active()).exercises
              .firstWhere((e) => e.id == exercise.id)
              .sets) {
        expect(set.weightKg, 40, reason: 'the weight carries over');
        await log.changeReps(set, exercise.target.repMax);
      }
      for (final set
          in (await active()).exercises
              .firstWhere((e) => e.id == exercise.id)
              .sets) {
        await log.setDone(set, done: true);
      }
      final id = await log.finish();
      expect(id, isNotNull);
      expect(await container.read(activeWorkoutProvider.future), isNull);

      final next = (await container.read(nextUpProvider.future))!;
      expect(next.day.weekday, 2);
      expect(next.inDays, 1);

      final targets = await container.read(
        dayTargetsProvider(first.day.id).future,
      );
      final index = first.day.items.indexWhere(
        (item) => item.exerciseId == exercise.exerciseId,
      );
      expect(
        targets[index].reason,
        anyOf(TargetReason.addWeight, TargetReason.addReps),
      );
    },
  );

  test('a workout without a finished set leaves no trace', () async {
    final log = container.read(activeWorkoutProvider.notifier);
    await log.startOpen();
    await log.add('barbell_curl');
    expect(await log.finish(), isNull);
    expect(await container.read(historyProvider.future), isEmpty);
  });

  test('today trains what the plan says until a workout runs', () async {
    final work = await container.read(todaysWorkProvider.future);
    expect(work.day!.weekday, 1);
    expect(work.groups, contains(MuscleGroup.arms));

    await container.read(activeWorkoutProvider.notifier).startOpen();
    await container.read(activeWorkoutProvider.notifier).add('leg_press');
    final open = await container.read(todaysWorkProvider.future);
    expect(open.exercises, {'leg_press'});
    expect(open.day, isNull);
    expect(open.groups, contains(MuscleGroup.legs));
  });

  test('accepting a proposal changes the plan once', () async {
    final plan = (await container.read(planProvider.future))!;
    final day = plan.days.first;
    final item = day.items.last;
    final checkIns = container.read(checkInsProvider.notifier);
    await checkIns.add(
      CheckIn(
        id: 0,
        createdAt: now,
        fromDate: DateTime(2025, 12),
        toDate: now,
        changes: const {MuscleGroup.arms: Change.same},
        notes: const [],
        proposals: [
          PlanProposal(
            dayId: day.id,
            exerciseId: item.exerciseId,
            fromSets: item.sets,
            toSets: item.sets + 2,
            group: MuscleGroup.arms,
            why: 'Test',
          ),
        ],
        usedAi: false,
      ),
    );
    final saved = (await container.read(checkInsProvider.future)).single;
    await checkIns.answer(saved, 0, ProposalStatus.accepted);

    final changed = (await container.read(planProvider.future))!;
    expect(changed.days.first.items.last.sets, item.sets + 2);
    final answered = (await container.read(checkInsProvider.future)).single;
    expect(answered.proposals.single.status, ProposalStatus.accepted);
  });

  group('reminders', () {
    Future<List<(int, int, String)>> set() async => [
      for (final reminder in await container.read(remindersProvider.future))
        (reminder.at.day, reminder.at.hour, reminder.title),
    ];

    test('are off until someone wants them', () async {
      expect(await set(), isEmpty);
      expect(phone.asked, isFalse);
    });

    test('follow the time, the log and the phone', () async {
      await phone.ask();
      final profile = container.read(profileProvider.notifier);
      await profile.change((p) => p.copyWith(remindAt: () => 19 * 60));
      final [first, second] = (await container.read(planProvider.future))!.days;
      expect((await set()).first, (2, 19, '${first.name} today'));
      await profile.change((p) => p.copyWith(remindAt: () => 17 * 60));
      expect((await set()).first.$1, 3, reason: 'five has passed today');
      await profile.change((p) => p.copyWith(remindAt: () => 19 * 60));

      // Whoever trains now needs no reminder of it, and no false one later.
      final log = container.read(activeWorkoutProvider.notifier);
      await log.start(first);
      expect((await set()).first, (3, 19, '${second.name} today'));
      await log.discard();
      expect((await set()).first, (2, 19, '${first.name} today'));

      await log.start(first);
      final exercise = (await active()).exercises.first;
      await log.setDone(exercise.sets.first, done: true);
      final id = (await log.finish())!;
      expect((await set()).first, (3, 19, '${second.name} today'));
      await container.read(servicesProvider).workouts.delete(id);
      container.read(logVersionProvider.notifier).bump();
      expect((await set()).first, (2, 19, '${first.name} today'));

      phone.agrees = false;
      container.read(todayProvider.notifier).refresh();
      expect(await set(), isEmpty);
    });
  });

  test('permission counts only for the current privacy text', () {
    final privacy = container.read(servicesProvider).privacy;
    expect(privacy.covers(null), isFalse);
    expect(privacy.covers(DateTime(2026)), isFalse);
    expect(privacy.covers(DateTime(2027)), isTrue);
    expect(privacy.sections.expand((s) => s.text).join(), contains('Test'));
  });
}
