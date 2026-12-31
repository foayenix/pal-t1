import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/exercise_text.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/body_map.dart';
import '../../core/widgets/common.dart';
import '../../models/plan.dart';
import '../../models/profile.dart';
import '../../models/workout.dart';
import '../../providers/providers.dart';
import '../../services/training/strength.dart';
import '../../services/training/volume.dart';

/// A finished workout: right after it, with what comes next, or later from the
/// log.
class ReportScreen extends ConsumerWidget {
  const ReportScreen({super.key, required this.id, this.justDone = false});

  final int id;
  final bool justDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workout = ref.watch(workoutProvider(id)).value;
    if (workout == null) return const Scaffold(body: SizedBox.shrink());
    final library = ref.watch(libraryProvider);
    final profile = ref.watch(profileProvider);
    final records = ref.watch(recordsProvider(id)).value ?? const [];
    final sets = loggedSets(workout.exercises, library);
    final lifted = profile.unit.fromKg(liftedKg(workout, library));
    final today = ref.watch(todayProvider);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !justDone,
        actions: [
          if (!justDone)
            PopupMenuButton<VoidCallback>(
              tooltip: 'More',
              onSelected: (action) => action(),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: () => _delete(context, ref),
                  child: Text(
                    'Delete this workout',
                    style: TextStyle(color: context.pal.danger),
                  ),
                ),
              ],
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  pagePadding,
                  0,
                  pagePadding,
                  28,
                ),
                children: [
                  WithPicture(
                    text: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          justDone
                              ? 'Done'
                              : '${weekdayName(workout.startedAt.weekday)}, '
                                    '${shortDate(workout.startedAt, now: today)}',
                          style: context.text.titleSmall?.copyWith(
                            color: context.pal.good,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Semantics(
                          header: true,
                          child: Text(
                            workout.name,
                            style: context.text.headlineLarge,
                          ),
                        ),
                      ],
                    ),
                    picture: BodyMap(
                      height: 128,
                      figure: profile.figure,
                      label: 'Muscles you trained',
                      levels: {
                        for (final entry in sets.entries)
                          entry.key: (entry.value / 4).clamp(.25, 1),
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  _Numbers(
                    values: [
                      // Another app may not have kept it.
                      if (workout.duration > Duration.zero)
                        (duration(workout.duration), 'time'),
                      (
                        '${workout.setsDone}',
                        workout.setsDone == 1 ? 'set' : 'sets',
                      ),
                      if (lifted > 0)
                        (
                          '${thousands(lifted)} ${profile.unit.label}',
                          'lifted',
                        ),
                    ],
                  ),
                  if (records.isNotEmpty) ...[
                    const SectionTitle('New bests'),
                    for (final record in records)
                      _Record(record: record, unit: profile.unit),
                  ],
                  if (justDone) ...[
                    const SectionTitle('Next time'),
                    for (final logged in workout.exercises)
                      _Next(workout: workout, logged: logged),
                  ] else ...[
                    const SectionTitle('What you did'),
                    for (final (i, logged) in workout.exercises.indexed) ...[
                      if (i > 0) const Divider(),
                      _Done(logged: logged, unit: profile.unit),
                    ],
                  ],
                ],
              ),
            ),
            if (justDone)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  pagePadding,
                  10,
                  pagePadding,
                  12,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => context.pop(),
                    child: const Text('Done'),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    if (!await confirm(
      context,
      title: 'Delete this workout?',
      text:
          'It also disappears from your charts, and PAL no longer uses it '
          'for your targets.',
      yes: 'Delete',
      danger: true,
    )) {
      return;
    }
    if (context.mounted) context.pop();
    await deleteWorkout(ref, id);
  }
}

class _Numbers extends StatelessWidget {
  const _Numbers({required this.values});

  final List<(String, String)> values;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 28,
    runSpacing: 10,
    children: [
      for (final (value, label) in values)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: context.text.displaySmall),
            Text(label, style: context.text.bodySmall),
          ],
        ),
    ],
  );
}

class _Record extends ConsumerWidget {
  const _Record({required this.record, required this.unit});

  final PersonalRecord record;
  final WeightUnit unit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exercise = ref.watch(libraryProvider).exercise(record.exerciseId)!;
    final detail = switch (record.kind) {
      RecordKind.weight when record.previous == 0 =>
        'Your first time with extra weight.',
      RecordKind.weight =>
        'Your heaviest so far. Before: ${weight(record.previous, unit)}.',
      RecordKind.strength =>
        'Your strongest set so far, for an estimated max '
            'of ${unit.fromKg(estimatedMax(record.set.weightKg!, record.set.reps)!).round()} '
            '${unit.label}.',
      RecordKind.reps =>
        'The most ${(record.set.weightKg ?? 0) > 0 ? 'with this weight' : 'in one set'} '
            'so far. Before: ${record.previous.round()}.',
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Panel(
        color: context.pal.goodWash,
        child: Row(
          children: [
            Icon(Icons.emoji_events_outlined, color: context.pal.good),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${exercise.name}: ${setText(exercise, record.set, unit)}',
                    style: context.text.titleMedium,
                  ),
                  Text(detail, style: context.text.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What PAL asks for the next time, and why.
class _Next extends ConsumerWidget {
  const _Next({required this.workout, required this.logged});

  final Workout workout;
  final WorkoutExercise logged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trainer = ref.watch(trainerProvider);
    final exercise = trainer.library.exercise(logged.exerciseId)!;
    final unit = trainer.profile.unit;
    final planned = ref
        .watch(planProvider)
        .value
        ?.dayById(workout.planDayId)
        ?.items
        .where((item) => item.exerciseId == logged.exerciseId)
        .firstOrNull;
    final PlanItem item =
        planned ?? trainer.builder.itemFor(exercise, sets: logged.target.sets);
    final state = ref.watch(targetProvider(PlanItemKey(item)));
    // Until it is worked out again, the old value is about the last session.
    if (state.isLoading || state.value == null) return const SizedBox.shrink();
    final target = state.requireValue;
    final change = changeOf(target);
    final load = loadText(exercise, target.weightKg, unit);
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(exercise.name, style: context.text.titleMedium),
              ),
              const SizedBox(width: 12),
              Text(
                load ??
                    '${target.aim} ${measureWord(exercise.measure, target.aim)}',
                style: context.text.headlineSmall?.copyWith(height: 1),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(unbroken(target.why), style: context.text.bodySmall),
          if (change != null && change.up)
            Padding(
              padding: const EdgeInsets.only(top: 7),
              child: Tag(change.text, icon: Icons.arrow_upward, good: true),
            ),
        ],
      ),
    );
  }
}

class _Done extends ConsumerWidget {
  const _Done({required this.logged, required this.unit});

  final WorkoutExercise logged;
  final WeightUnit unit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exercise = ref.watch(libraryProvider).exercise(logged.exerciseId)!;
    return InkWell(
      onTap: () => context.push('/exercise/${exercise.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(exercise.name, style: context.text.titleMedium),
            const SizedBox(height: 2),
            Text(
              setsText(exercise, logged.workingSets, unit),
              style: context.text.bodyMedium,
            ),
            if (logged.effort != null)
              Text(
                'Felt ${logged.effort!.label.toLowerCase()}',
                style: context.text.bodySmall,
              ),
          ],
        ),
      ),
    );
  }
}
