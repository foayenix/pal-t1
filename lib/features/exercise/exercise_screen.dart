import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/exercise_text.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/body_map.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/trend_chart.dart';
import '../../models/exercise.dart';
import '../../models/profile.dart';
import '../../models/workout.dart';
import '../../providers/providers.dart';
import '../../services/training/lifts.dart';
import '../../services/training/strength.dart';
import 'how_to.dart';

/// Everything about one exercise: how to do it, what it trains and how the
/// person is doing.
class ExerciseScreen extends ConsumerWidget {
  const ExerciseScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(libraryProvider);
    final exercise = library.exercise(id);
    if (exercise == null) return Scaffold(appBar: AppBar());
    final profile = ref.watch(profileProvider);
    final sessions = ref.watch(sessionsProvider(id)).value ?? const [];
    final helps = exercise.secondary;
    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          pagePadding,
          0,
          pagePadding,
          MediaQuery.paddingOf(context).bottom + 32,
        ),
        children: [
          Semantics(
            header: true,
            child: Text(exercise.name, style: context.text.headlineLarge),
          ),
          const SizedBox(height: 12),
          if (!exercise.isCardio)
            Align(
              alignment: Alignment.centerLeft,
              child: Tag(
                exercise.compound
                    ? 'Compound: several joints and muscles work together'
                    : 'Isolation: one joint, one area',
              ),
            ),
          if (exercise.primary.isNotEmpty) ...[
            const SizedBox(height: 20),
            BodyMap(
              height: 220,
              figure: profile.figure,
              label: 'Trains ${muscleText(exercise.primary)}',
              levels: BodyMap.forMuscles(exercise.primary, helps),
            ),
            const SizedBox(height: 14),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: 'Trains ',
                    style: TextStyle(color: context.pal.soft),
                  ),
                  TextSpan(text: '${muscleText(exercise.primary)}.'),
                  if (helps.isNotEmpty) ...[
                    TextSpan(
                      text: ' Helped by ',
                      style: TextStyle(color: context.pal.soft),
                    ),
                    TextSpan(text: '${muscleText(helps)}.'),
                  ],
                ],
              ),
              style: context.text.bodyMedium,
            ),
          ],
          HowTo(exercise),
          if (sessions.isNotEmpty)
            _Progress(exercise: exercise, sessions: sessions),
          if (exercise.needs.isNotEmpty) ...[
            const SectionTitle('Equipment'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final options in exercise.needs)
                  for (final option in options)
                    if (library.equipmentById(option) case final equipment?)
                      ActionChip(
                        label: Text(equipment.name),
                        onPressed: () =>
                            context.push('/equipment/${equipment.id}'),
                      ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Progress extends ConsumerWidget {
  const _Progress({required this.exercise, required this.sessions});

  final Exercise exercise;

  /// Newest first.
  final List<ExerciseSession> sessions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unit = ref.watch(profileProvider.select((p) => p.unit));
    final today = ref.watch(todayProvider);
    final body = ref.watch(bodyWeightProvider);
    final progress = progressOf(exercise, sessions, bodyKg: body);
    final estimated = progress.estimated && progress.values.length > 1;
    final word = measureWord(exercise.measure);
    double? valueOf(ExerciseSession session) {
      if (!estimated) {
        return session.sets.map((set) => set.reps).reduce(max).toDouble();
      }
      final kg = sessionMax(exercise, session.sets, bodyKg: body);
      return kg == null ? null : unit.fromKg(kg);
    }

    final points = <TrendPoint>[
      for (final session in sessions.reversed)
        if (valueOf(session) case final value?)
          (date: session.date, value: value),
    ];
    return OneByOne(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle('Your progress'),
          if (points.length > 1) ...[
            Text(
              estimated ? 'Estimated max' : 'Best set',
              style: context.text.titleSmall,
            ),
            Text(
              estimated
                  ? _explain(exercise, body, unit)
                  : 'The most $word in one set.',
              style: context.text.bodySmall,
            ),
            const SizedBox(height: 8),
            TrendChart(
              points: points,
              now: today,
              format: (value) => estimated
                  ? '${number(value)} ${unit.label}'
                  : '${value.round()} $word',
            ),
            const SizedBox(height: 14),
          ],
          for (final (i, session) in sessions.take(6).indexed) ...[
            if (i > 0) const Divider(),
            InkWell(
              onTap: () => context.push('/history/${session.workoutId}'),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 11),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 92,
                      child: Text(
                        shortDate(session.date, now: today),
                        style: context.text.bodySmall,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        setsText(exercise, session.sets, unit),
                        style: context.text.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _explain(Exercise exercise, double? body, WeightUnit unit) {
    const once = 'What you could probably lift once, worked out from your sets';
    if (exercise.load != LoadType.bodyweight &&
        exercise.load != LoadType.assisted) {
      return '$once.';
    }
    final counted = exercise.load == LoadType.bodyweight
        ? 'with your body'
        : 'with your body and without the help';
    return body == null
        ? '$once, $counted. Counted for ${weight(typicalBodyKg, unit)} until '
              'you enter your weight under Progress.'
        : '$once, $counted.';
  }
}
