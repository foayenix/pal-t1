import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/exercise_text.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../models/exercise.dart';
import '../../models/plan.dart';
import '../../models/workout.dart';
import '../../providers/providers.dart';
import '../../services/training/equipment_fit.dart';
import '../../services/training/swaps.dart';
import '../exercise/how_to.dart';
import '../exercise/swap_sheet.dart';
import '../workout/workout_screen.dart';

/// What to do with one piece of equipment, today first.
class EquipmentScreen extends ConsumerStatefulWidget {
  const EquipmentScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<EquipmentScreen> createState() => _EquipmentScreenState();
}

class _EquipmentScreenState extends ConsumerState<EquipmentScreen> {
  String? _chosen;
  bool _all = false;
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _choose(Exercise exercise) {
    setState(() => _chosen = exercise.id);
    _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(libraryProvider);
    final equipment = library.equipmentById(widget.id);
    final work = ref.watch(todaysWorkProvider).value;
    if (equipment == null || work == null) return Scaffold(appBar: AppBar());

    final exercises = forEquipment(
      equipment.id,
      library,
      todayExercises: work.exercises,
      todayGroups: work.groups,
    );
    final exercise = library.exercise(_chosen) ?? exercises.firstOrNull;
    final others = [
      for (final other in exercises)
        if (other.id != exercise?.id) other,
    ];
    final shown = _all ? others : others.take(5).toList();
    return Scaffold(
      appBar: AppBar(
        actions: [
          TextButton.icon(
            onPressed: () => context.pushReplacement('/scan'),
            icon: const Icon(Icons.photo_camera_outlined, size: 20),
            label: const Text('Scan another'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        controller: _scroll,
        padding: EdgeInsets.fromLTRB(
          pagePadding,
          0,
          pagePadding,
          MediaQuery.paddingOf(context).bottom + 32,
        ),
        children: [
          Semantics(
            header: true,
            child: Text(equipment.name, style: context.text.headlineLarge),
          ),
          const SizedBox(height: 16),
          if (exercise != null)
            _ForToday(
              exercise: exercise,
              // The title says it already.
              named:
                  exercise.name.toLowerCase() != equipment.name.toLowerCase(),
            ),
          const SectionTitle('Set it up'),
          Steps(equipment.setup),
          Remark(
            equipment.safety,
            icon: Icons.warning_amber_rounded,
            caution: true,
          ),
          if (exercise != null) HowTo(exercise),
          if (others.isNotEmpty) ...[
            const SectionTitle('What else you can do here'),
            for (final (i, other) in shown.indexed) ...[
              if (i > 0) const Divider(),
              InkWell(
                onTap: () => _choose(other),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(other.name, style: context.text.titleMedium),
                            const SizedBox(height: 2),
                            Text(
                              other.isCardio
                                  ? 'Cardio'
                                  : muscleText(other.primary),
                              style: context.text.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      if (work.exercises.contains(other.id))
                        const Tag('In your workout'),
                      Icon(Icons.chevron_right, color: context.pal.faint),
                    ],
                  ),
                ),
              ),
            ],
            if (others.length > shown.length)
              TextButton(
                onPressed: () => setState(() => _all = true),
                child: Text('Show all ${others.length}'),
              ),
          ],
        ],
      ),
    );
  }
}

/// Says how the exercise fits into this moment, and offers the next step.
class _ForToday extends ConsumerWidget {
  const _ForToday({required this.exercise, required this.named});

  final Exercise exercise;
  final bool named;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(libraryProvider);
    final active = ref.watch(activeWorkoutProvider).value;
    final plan = ref.watch(planProvider).value;
    final next = ref.watch(nextUpProvider).value;
    final day = active == null ? next?.day : plan?.dayById(active.planDayId);
    final fit = fitOf(
      exercise,
      library: library,
      plan: plan,
      day: day,
      active: active,
    );
    final logged = active?.exercises
        .where((e) => e.exerciseId == exercise.id)
        .firstOrNull;
    final item =
        fit.item ?? ref.watch(trainerProvider).builder.itemFor(exercise);
    final target =
        logged?.target ?? ref.watch(targetProvider(PlanItemKey(item))).value;
    final today = next?.inDays == 0;
    final muscles = muscleText(exercise.primary);
    final (label, text) = _words(fit, muscles, today: today, next: next?.day);
    final c = context.pal;
    final good =
        fit.fit == Fit.now || fit.fit == Fit.planned || fit.fit == Fit.suits;
    final unit = ref.watch(profileProvider.select((p) => p.unit));
    final load = loadText(exercise, target?.weightKg, unit);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: good ? c.accent : c.line,
          width: good ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            style: context.text.titleSmall?.copyWith(
              color: good ? c.accentText : c.soft,
            ),
          ),
          if (named) ...[
            const SizedBox(height: 4),
            Text(exercise.name, style: context.text.headlineSmall),
          ],
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  target == null
                      ? itemGoal(exercise, item)
                      : targetGoal(exercise, target),
                  style: context.text.titleSmall,
                ),
              ),
              if (load != null) ...[
                const SizedBox(width: 12),
                Text(load, style: context.text.headlineSmall),
              ],
            ],
          ),
          if (target != null && fit.fit != Fit.nowhere) ...[
            const SizedBox(height: 6),
            Text(unbroken(target.why), style: context.text.bodyMedium),
          ],
          if (text != null) ...[
            const SizedBox(height: 6),
            Text(text, style: context.text.bodyMedium),
          ],
          ..._actions(context, ref, fit, active, today: today),
        ],
      ),
    );
  }

  (String, String?) _words(
    EquipmentFit fit,
    String muscles, {
    required bool today,
    required PlanDay? next,
  }) {
    if (exercise.isCardio) {
      return (
        'Warm-up or finish',
        'Do 5 easy minutes before you lift, or the full time afterwards.',
      );
    }
    final when = next == null || today
        ? 'today'
        : 'on ${weekdayName(next.weekday)}';
    return switch (fit.fit) {
      Fit.now => ('In your workout now', null),
      Fit.planned => (
        today ? 'In today\'s workout' : 'In your next workout, $when',
        null,
      ),
      Fit.suits => (
        today || next == null ? 'Fits today' : 'Fits your next workout',
        'It trains $muscles, which you train $when.',
      ),
      Fit.otherDay => (
        'Planned for ${weekdayName(fit.day!.weekday)}',
        'Save it for ${fit.day!.name}, so your $muscles get their rest.',
      ),
      Fit.otherArea => (
        'Not for today',
        'It trains $muscles. Your plan does that on '
            '${weekdayName(fit.day!.weekday)}, in ${fit.day!.name}.',
      ),
      Fit.nowhere => (
        'Not in your plan yet',
        'It trains $muscles, and no day in your plan does.',
      ),
    };
  }

  List<Widget> _actions(
    BuildContext context,
    WidgetRef ref,
    EquipmentFit fit,
    Workout? active, {
    required bool today,
  }) {
    final log = ref.read(activeWorkoutProvider.notifier);
    final main = <Widget>[];
    final quiet = <Widget>[];
    void add(List<Widget> list, String text, Future<void> Function() act) {
      list.add(const SizedBox(height: 10));
      list.add(
        list == main
            ? FilledButton(onPressed: act, child: Text(text))
            : ElevatedButton(onPressed: act, child: Text(text)),
      );
    }

    final day = fit.day;
    final instead = fit.instead;
    if (active != null) {
      if (fit.fit == Fit.now) {
        add(
          main,
          'Go to this exercise',
          () async => openWorkoutAt(context, exercise.id),
        );
      } else {
        if (instead != null) {
          final old = active.exercises.firstWhere(
            (logged) => logged.exerciseId == instead.id,
          );
          add(main, 'Do it instead of ${instead.name}', () async {
            await log.swap(old, exercise.id);
            if (context.mounted) openWorkoutAt(context, exercise.id);
          });
        }
        final list = instead == null && fit.fit == Fit.suits ? main : quiet;
        add(list, 'Add it to this workout', () async {
          await log.add(exercise.id);
          if (context.mounted) openWorkoutAt(context, exercise.id);
        });
      }
    } else if (day != null) {
      switch (fit.fit) {
        case Fit.planned:
          add(
            main,
            today ? 'Start this workout' : 'Start this workout today',
            () async {
              await log.start(day);
              if (context.mounted) openWorkoutAt(context, exercise.id);
            },
          );
        case Fit.suits || Fit.otherArea when !exercise.isCardio:
          if (instead != null) {
            add(
              quiet,
              'Put it in your plan instead of ${instead.name}',
              () async {
                await swapInPlan(ref, day.id, instead, exercise);
                if (context.mounted) {
                  showNote(context, '${day.name} now has ${exercise.name}.');
                }
              },
            );
          }
          add(quiet, 'Add it to ${day.name}', () async {
            await ref
                .read(planProvider.notifier)
                .editDay(
                  day.id,
                  (day) => day.copyWith(
                    items: [
                      ...day.items,
                      ref.read(trainerProvider).builder.itemFor(exercise),
                    ],
                  ),
                );
            if (context.mounted) {
              showNote(context, '${day.name} now has ${exercise.name}.');
            }
          });
        default:
      }
    }
    return [
      if (main.isNotEmpty || quiet.isNotEmpty) const SizedBox(height: 6),
      ...main,
      ...quiet,
    ];
  }
}
