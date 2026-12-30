import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/utils/format.dart';
import '../core/utils/haptics.dart';
import '../models/check_in.dart';
import '../models/library.dart';
import '../models/muscle.dart';
import '../models/photo.dart';
import '../models/plan.dart';
import '../models/profile.dart';
import '../models/workout.dart';
import '../services/pal_services.dart';
import '../services/reminders/reminder_plan.dart';
import '../services/training/coach.dart';
import '../services/training/schedule.dart';
import '../services/training/strength.dart';
import '../services/training/trainer.dart';

/// Filled in by PalRoot once everything is open.
final servicesProvider = Provider<PalServices>(
  (ref) => throw StateError('The services are not open yet.'),
);

final libraryProvider = Provider<Library>(
  (ref) => ref.watch(servicesProvider).library,
);

/// The current day. Changes when the app comes back after midnight.
final todayProvider = NotifierProvider<Today, DateTime>(Today.new);

class Today extends Notifier<DateTime> {
  @override
  DateTime build() => _day();

  DateTime _day() => dayOf(ref.read(servicesProvider).now());

  /// For when the person comes back to PAL.
  void refresh() {
    state = _day();
    ref.invalidate(remindersAllowedProvider);
  }
}

// --- Profile and plan ---

final profileProvider = NotifierProvider<ProfileNotifier, Profile>(
  ProfileNotifier.new,
);

class ProfileNotifier extends Notifier<Profile> {
  @override
  Profile build() => ref.watch(servicesProvider).profile;

  Future<void> change(Profile Function(Profile profile) edit) async {
    state = edit(state);
    await ref.read(servicesProvider).settings.saveProfile(state);
  }

  /// Keeps something off Today for a number of [days].
  Future<void> hush(String key, {required int days}) {
    final now = ref.read(servicesProvider).now();
    return change(
      (p) => p.copyWith(
        quiet: {
          for (final entry in p.quiet.entries)
            if (entry.value.isAfter(now)) entry.key: entry.value,
          key: now.add(Duration(days: days)),
        },
      ),
    );
  }
}

final trainerProvider = Provider<Trainer>(
  (ref) => Trainer(ref.watch(libraryProvider), ref.watch(profileProvider)),
);

final planProvider = AsyncNotifierProvider<PlanNotifier, Plan?>(
  PlanNotifier.new,
);

class PlanNotifier extends AsyncNotifier<Plan?> {
  @override
  Future<Plan?> build() => ref.watch(servicesProvider).plans.active();

  /// Starts a new plan. The old one stays in the history.
  Future<void> replace(Plan plan) async {
    await ref.read(servicesProvider).plans.replace(plan);
    state = AsyncData(plan);
  }

  /// Saves edits to the current plan.
  Future<void> edit(Plan Function(Plan plan) change) async {
    final plan = await future;
    if (plan == null) return;
    final next = change(plan);
    await ref.read(servicesProvider).plans.update(next);
    state = AsyncData(next);
  }

  Future<void> editDay(String dayId, PlanDay Function(PlanDay day) change) =>
      edit((plan) {
        final day = plan.dayById(dayId);
        return day == null ? plan : plan.withDay(change(day));
      });
}

// --- Training log ---

/// Goes up whenever a workout is finished or deleted. Everything that reads
/// the log watches it.
final logVersionProvider = NotifierProvider<LogVersion, int>(LogVersion.new);

class LogVersion extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

/// Every finished workout, newest first.
final historyProvider = FutureProvider<List<Workout>>((ref) {
  ref.watch(logVersionProvider);
  return ref.watch(servicesProvider).workouts.finished();
});

/// Finished sessions of one exercise, newest first.
final sessionsProvider = FutureProvider.family<List<ExerciseSession>, String>((
  ref,
  exerciseId,
) {
  ref.watch(logVersionProvider);
  return ref.watch(servicesProvider).workouts.sessions(exerciseId);
});

/// One workout from the history.
final workoutProvider = FutureProvider.family<Workout?, int>((ref, id) {
  ref.watch(logVersionProvider);
  return ref.watch(servicesProvider).workouts.byId(id);
});

/// What the person did for the first time in one workout.
final recordsProvider = FutureProvider.family<List<PersonalRecord>, int>((
  ref,
  id,
) async {
  final library = ref.watch(libraryProvider);
  final workout = await ref.watch(workoutProvider(id).future);
  final records = <PersonalRecord>[];
  for (final logged in workout?.exercises ?? const <WorkoutExercise>[]) {
    final exercise = library.exercise(logged.exerciseId);
    if (exercise == null) continue;
    final sessions = await ref.watch(sessionsProvider(exercise.id).future);
    final record = newRecord(
      exercise: exercise,
      sets: logged.workingSets,
      earlier: [
        for (final session in sessions)
          if (session.date.isBefore(workout!.startedAt)) session,
      ],
    );
    if (record != null) records.add(record);
  }
  return records;
});

/// What to aim for next in one exercise.
final targetProvider = FutureProvider.family<Target, PlanItemKey>((
  ref,
  key,
) async {
  final trainer = ref.watch(trainerProvider);
  final history = await ref.watch(sessionsProvider(key.item.exerciseId).future);
  ref.watch(todayProvider);
  return trainer.target(
    key.item,
    history,
    now: ref.read(servicesProvider).now(),
  );
});

/// Lets a plan item be used as a key: equal when everything in it is equal.
@immutable
class PlanItemKey {
  const PlanItemKey(this.item);

  final PlanItem item;

  @override
  bool operator ==(Object other) =>
      other is PlanItemKey &&
      other.item.exerciseId == item.exerciseId &&
      other.item.sets == item.sets &&
      other.item.repMin == item.repMin &&
      other.item.repMax == item.repMax &&
      other.item.rest == item.rest;

  @override
  int get hashCode => Object.hash(
    item.exerciseId,
    item.sets,
    item.repMin,
    item.repMax,
    item.rest,
  );
}

/// The targets for a day, in the order of its exercises.
final dayTargetsProvider = FutureProvider.family<List<Target>, String>((
  ref,
  dayId,
) async {
  final plan = await ref.watch(planProvider.future);
  final items = plan?.dayById(dayId)?.items ?? const <PlanItem>[];
  return Future.wait([
    for (final item in items)
      ref.watch(targetProvider(PlanItemKey(item)).future),
  ]);
});

/// The workout to do next, or null without a plan.
final nextUpProvider = FutureProvider<NextUp?>((ref) async {
  final today = ref.watch(todayProvider);
  final plan = await ref.watch(planProvider.future);
  final history = await ref.watch(historyProvider.future);
  if (plan == null) return null;
  final last = history
      .where((workout) => workout.planDayId != null)
      .firstOrNull;
  return nextUp(
    plan,
    now: today,
    // Day ids start again in every plan.
    lastDayId: last == null || last.startedAt.isBefore(plan.createdAt)
        ? null
        : last.planDayId,
    lastAt: last?.startedAt,
  );
});

/// Keeps the coach quiet for the rest of a day in which someone has answered.
/// More than one remark a day would be nagging.
const coachHasSpoken = 'coach';

/// The one thing the coach has to say today, or null.
final coachProvider = FutureProvider<CoachNote?>((ref) async {
  final (wanted, waved) = ref.watch(
    profileProvider.select((p) => (p.coach, p.quiet)),
  );
  final today = ref.watch(todayProvider);
  final next = await ref.watch(nextUpProvider.future);
  final plan = await ref.watch(planProvider.future);
  final quiet = {
    for (final entry in waved.entries)
      if (entry.value.isAfter(today)) entry.key,
  };
  if (!wanted || quiet.contains(coachHasSpoken)) return null;
  if (plan == null || next == null) return null;
  final (history, targets, weights) = await (
    ref.watch(historyProvider.future),
    ref.watch(dayTargetsProvider(next.day.id).future),
    ref.watch(weightsProvider.future),
  ).wait;
  return Coach(
    plan: plan,
    library: ref.watch(libraryProvider),
    workouts: history,
    now: today,
    bodyKg: weights.lastOrNull?.kg,
    today: [
      for (final (i, item) in next.day.items.indexed)
        (item.exerciseId, targets[i]),
    ],
  ).note(quiet: quiet);
});

/// The workout that is going on, or null.
final activeWorkoutProvider = AsyncNotifierProvider<ActiveWorkout, Workout?>(
  ActiveWorkout.new,
);

class ActiveWorkout extends AsyncNotifier<Workout?> {
  @override
  Future<Workout?> build() => ref.watch(servicesProvider).workouts.active();

  PalServices get _services => ref.read(servicesProvider);

  Future<void> _reload() async =>
      state = AsyncData(await _services.workouts.active());

  /// Starts the workout of a plan day with today's targets.
  Future<void> start(PlanDay day) async {
    if (await future != null) return;
    final targets = [
      for (final item in day.items)
        (
          item.exerciseId,
          await ref.read(targetProvider(PlanItemKey(item)).future),
        ),
    ];
    await _services.workouts.start(
      name: day.name,
      planDayId: day.id,
      now: _services.now(),
      exercises: targets,
    );
    await _reload();
  }

  /// Starts without a plan, for a day that goes differently.
  Future<void> startOpen() async {
    if (await future != null) return;
    await _services.workouts.start(
      name: 'Open workout',
      planDayId: null,
      now: _services.now(),
      exercises: const [],
    );
    await _reload();
  }

  Future<Target> _targetFor(String exerciseId, {int sets = 3}) {
    final trainer = ref.read(trainerProvider);
    final item = trainer.builder.itemFor(
      trainer.library.exercise(exerciseId)!,
      sets: sets,
    );
    return ref.read(targetProvider(PlanItemKey(item)).future);
  }

  Future<void> add(String exerciseId) async {
    final workout = await future;
    if (workout == null) return;
    final target = await _targetFor(exerciseId);
    await _services.workouts.addExercise(workout.id, exerciseId, target);
    await _reload();
  }

  Future<void> swap(WorkoutExercise old, String exerciseId) async {
    final target = await _targetFor(exerciseId, sets: old.target.sets);
    await _services.workouts.replaceExercise(old.id, exerciseId, target);
    await _reload();
  }

  Future<void> remove(WorkoutExercise exercise) async {
    await _services.workouts.removeExercise(exercise.id);
    await _reload();
  }

  Future<void> setEffort(WorkoutExercise exercise, Effort effort) async {
    await _services.workouts.setEffort(
      exercise.id,
      exercise.effort == effort ? null : effort,
    );
    await _reload();
  }

  Future<void> addSet(WorkoutExercise exercise) async {
    await _services.workouts.addSet(exercise.id, exercise.target);
    await _reload();
  }

  Future<void> addWarmup(
    WorkoutExercise exercise,
    List<({double? weightKg, int reps})> sets,
  ) async {
    for (final set in sets) {
      await _services.workouts.addWarmup(exercise.id, set.weightKg, set.reps);
    }
    await _reload();
  }

  Future<void> removeSet(LoggedSet set) async {
    await _services.workouts.removeSet(set.id);
    await _reload();
  }

  /// Shows the change at once, so quick taps never wait for the disk.
  Future<void> _save(LoggedSet set) async {
    final workout = state.value;
    if (workout != null) state = AsyncData(workout.withSet(set));
    await _services.workouts.saveSet(set);
  }

  Future<void> setDone(LoggedSet set, {required bool done}) =>
      _save(set.withDoneAt(done ? _services.now() : null));

  Future<void> changeReps(LoggedSet set, int reps) => _save(set.withReps(reps));

  /// Changes the weight of [set] and of the sets after it that are not done.
  Future<void> changeWeight(
    WorkoutExercise exercise,
    LoggedSet set,
    double? weightKg,
  ) async {
    await _services.workouts.saveSet(set.withWeight(weightKg));
    if (!set.warmup) {
      await _services.workouts.applyWeight(exercise.id, weightKg, set.id);
    }
    await _reload();
  }

  /// Ends the workout and returns its id, or null when nothing was done.
  Future<int?> finish() async {
    final workout = await future;
    if (workout == null) return null;
    final empty = workout.setsDone == 0;
    if (empty) {
      await _services.workouts.delete(workout.id);
    } else {
      await _services.workouts.finish(workout.id, _services.now());
    }
    state = const AsyncData(null);
    ref.read(logVersionProvider.notifier).bump();
    return empty ? null : workout.id;
  }

  Future<void> discard() async {
    final workout = await future;
    if (workout == null) return;
    await _services.workouts.delete(workout.id);
    state = const AsyncData(null);
  }
}

/// Deletes a workout from the history.
Future<void> deleteWorkout(WidgetRef ref, int id) async {
  await ref.read(servicesProvider).workouts.delete(id);
  ref.read(logVersionProvider.notifier).bump();
}

// --- Rest timer ---

/// A countdown that is running.
@immutable
class RestState {
  const RestState({required this.endsAt, required this.seconds});

  final DateTime endsAt;
  final int seconds;
}

final restProvider = NotifierProvider<RestNotifier, RestState?>(
  RestNotifier.new,
);

class RestNotifier extends Notifier<RestState?> {
  Timer? _timer;

  @override
  RestState? build() {
    ref.onDispose(() => _timer?.cancel());
    return null;
  }

  void start(int seconds) => _set(
    ref.read(servicesProvider).now().add(Duration(seconds: seconds)),
    seconds,
  );

  void extend(int seconds) {
    final rest = state;
    if (rest == null) return;
    _set(rest.endsAt.add(Duration(seconds: seconds)), rest.seconds + seconds);
  }

  void _set(DateTime endsAt, int seconds) {
    _timer?.cancel();
    state = RestState(endsAt: endsAt, seconds: seconds);
    _timer = Timer(endsAt.difference(ref.read(servicesProvider).now()), () {
      state = null;
      unawaited(buzz());
    });
  }

  void stop() {
    _timer?.cancel();
    state = null;
  }
}

// --- Reminders ---

/// Set once someone has said no to reminders, so that Today does not offer them
/// again.
const reminderOffer = 'reminders';

/// Whether the phone lets PAL show reminders. The person can change that in the
/// phone's settings, so this is asked again whenever they come back.
final remindersAllowedProvider = FutureProvider<bool>(
  (ref) => ref.watch(servicesProvider).reminders.allowed(),
);

/// What the phone should say next if nobody opens PAL.
final remindersProvider = FutureProvider<List<Reminder>>((ref) async {
  final minutes = ref.watch(profileProvider.select((p) => p.remindAt));
  if (minutes == null) return const [];
  ref.watch(todayProvider);
  // A workout that starts or ends matters here, a set that is done does not.
  ref.watch(
    activeWorkoutProvider.select((w) => (w.value?.id, w.value?.startedAt)),
  );
  final (allowed, plan, history, open) = await (
    ref.watch(remindersAllowedProvider.future),
    ref.watch(planProvider.future),
    ref.watch(historyProvider.future),
    ref.read(activeWorkoutProvider.future),
  ).wait;
  if (!allowed || plan == null) return const [];
  final last = history
      .where((workout) => workout.planDayId != null)
      .firstOrNull;
  // Someone in the middle of a workout needs no reminder of it.
  final openDay = open?.planDayId;
  final lastAt = openDay == null ? last?.startedAt : open?.startedAt;
  return upcomingReminders(
    plan,
    now: ref.read(servicesProvider).now(),
    minutes: minutes,
    lastDayId: lastAt == null || lastAt.isBefore(plan.createdAt)
        ? null
        : openDay ?? last?.planDayId,
    lastDayAt: lastAt,
    trainedAt: open?.startedAt ?? history.firstOrNull?.startedAt,
  );
});

/// Turns reminders on, at the time that fits the log. The phone may ask the
/// person first. Returns whether it lets PAL show them.
Future<bool> turnOnReminders(WidgetRef ref) async {
  final services = ref.read(servicesProvider);
  final profile = ref.read(profileProvider.notifier);
  final history = await ref.read(historyProvider.future);
  final allowed = await services.reminders.ask();
  await profile.change(
    (p) => p.copyWith(remindAt: () => p.remindAt ?? usualReminderTime(history)),
  );
  if (ref.context.mounted) ref.invalidate(remindersAllowedProvider);
  return allowed;
}

// --- Photos, body weight and check-ins ---

/// Every progress photo on this phone, newest first.
final photosProvider =
    AsyncNotifierProvider<PhotosNotifier, List<ProgressPhoto>>(
      PhotosNotifier.new,
    );

class PhotosNotifier extends AsyncNotifier<List<ProgressPhoto>> {
  @override
  Future<List<ProgressPhoto>> build() async =>
      (await _find(ref.watch(servicesProvider))).here;

  PalServices get _services => ref.read(servicesProvider);

  Future<void> _reload() async =>
      state = AsyncData((await _find(_services)).here);

  /// Stops looking for the photos in [lostPhotosProvider].
  Future<void> forgetLost() async {
    for (final photo in (await _find(_services)).lost) {
      await _services.progress.deletePhoto(photo.id);
    }
    await _reload();
  }

  Future<void> add(
    Uint8List bytes, {
    required Pose pose,
    required DateTime takenAt,
  }) async {
    final file = await _services.photos.add(bytes, pose: pose);
    await _services.progress.addPhoto(takenAt: takenAt, pose: pose, file: file);
    await _reload();
  }

  Future<void> move(
    ProgressPhoto photo, {
    DateTime? takenAt,
    Pose? pose,
  }) async {
    await _services.progress.movePhoto(
      photo.id,
      takenAt ?? photo.takenAt,
      pose ?? photo.pose,
    );
    await _reload();
  }

  Future<void> delete(ProgressPhoto photo) async {
    await _services.progress.deletePhoto(photo.id);
    await _reload();
    await _services.photos.remove(photo.file);
    await _services.clearCopies();
  }
}

/// Photos that are in the list but whose files are not on this phone. Android
/// leaves the files out of its own backup, so this happens on a new phone.
final lostPhotosProvider = FutureProvider<int>((ref) async {
  await ref.watch(photosProvider.future);
  return (await _find(ref.watch(servicesProvider))).lost.length;
});

Future<({List<ProgressPhoto> here, List<ProgressPhoto> lost})> _find(
  PalServices services,
) async {
  final here = <ProgressPhoto>[];
  final lost = <ProgressPhoto>[];
  for (final photo in await services.progress.photos()) {
    (services.photos.file(photo.file).existsSync() ? here : lost).add(photo);
  }
  return (here: here, lost: lost);
}

/// Body weight, oldest first.
final weightsProvider =
    AsyncNotifierProvider<WeightsNotifier, List<BodyWeight>>(
      WeightsNotifier.new,
    );

class WeightsNotifier extends AsyncNotifier<List<BodyWeight>> {
  @override
  Future<List<BodyWeight>> build() =>
      ref.watch(servicesProvider).progress.weights();

  Future<void> save(DateTime date, double kg) async {
    final progress = ref.read(servicesProvider).progress;
    await progress.saveWeight(date, kg);
    state = AsyncData(await progress.weights());
  }

  Future<void> delete(BodyWeight weight) async {
    final progress = ref.read(servicesProvider).progress;
    await progress.deleteWeight(weight.id);
    state = AsyncData(await progress.weights());
  }
}

/// The latest body weight in kg, or null when none was entered.
final bodyWeightProvider = Provider<double?>(
  (ref) => ref.watch(weightsProvider).value?.lastOrNull?.kg,
);

/// Photo comparisons, newest first.
final checkInsProvider = AsyncNotifierProvider<CheckInsNotifier, List<CheckIn>>(
  CheckInsNotifier.new,
);

class CheckInsNotifier extends AsyncNotifier<List<CheckIn>> {
  @override
  Future<List<CheckIn>> build() =>
      ref.watch(servicesProvider).progress.checkIns();

  Future<int> add(CheckIn checkIn) async {
    final progress = ref.read(servicesProvider).progress;
    final id = await progress.addCheckIn(checkIn);
    state = AsyncData(await progress.checkIns());
    return id;
  }

  /// Accepts or declines one proposal. Accepting changes the plan.
  Future<void> answer(CheckIn checkIn, int index, ProposalStatus status) async {
    final proposal = checkIn.proposals[index];
    if (status == ProposalStatus.accepted) {
      await ref
          .read(planProvider.notifier)
          .editDay(
            proposal.dayId,
            (day) => day.copyWith(
              items: [
                for (final item in day.items)
                  item.exerciseId == proposal.exerciseId
                      ? item.copyWith(sets: proposal.toSets)
                      : item,
              ],
            ),
          );
    }
    final progress = ref.read(servicesProvider).progress;
    await progress.saveProposals(checkIn.id, [
      for (final (i, old) in checkIn.proposals.indexed)
        i == index ? old.withStatus(status) : old,
    ]);
    state = AsyncData(await progress.checkIns());
  }
}

/// Equipment ids, most recently scanned first.
final recentScansProvider = AsyncNotifierProvider<RecentScans, List<String>>(
  RecentScans.new,
);

class RecentScans extends AsyncNotifier<List<String>> {
  @override
  Future<List<String>> build() =>
      ref.watch(servicesProvider).progress.recentScans();

  Future<void> add(String equipmentId) async {
    final services = ref.read(servicesProvider);
    await services.progress.addScan(equipmentId, services.now());
    state = AsyncData(await services.progress.recentScans());
  }
}

/// What today trains: the running workout, or else the next one in the plan.
typedef TodaysWork = ({
  Set<String> exercises,
  Set<MuscleGroup> groups,
  PlanDay? day,
});

final todaysWorkProvider = FutureProvider<TodaysWork>((ref) async {
  final library = ref.watch(libraryProvider);
  final active = await ref.watch(activeWorkoutProvider.future);
  final plan = await ref.watch(planProvider.future);
  final next = await ref.watch(nextUpProvider.future);
  final day = active == null ? next?.day : plan?.dayById(active.planDayId);
  final exercises = active == null
      ? {for (final item in day?.items ?? const <PlanItem>[]) item.exerciseId}
      : {for (final exercise in active.exercises) exercise.exerciseId};
  return (
    exercises: exercises,
    groups: {
      ...?day?.groups,
      for (final id in exercises) ...?library.exercise(id)?.primaryGroups,
    },
    day: day,
  );
});
