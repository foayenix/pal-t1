import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/exercise_text.dart';
import '../../core/utils/format.dart';
import '../../core/utils/haptics.dart';
import '../../models/exercise.dart';
import '../../models/workout.dart';
import '../../providers/providers.dart';
import 'set_editing.dart';

/// The one thing to do now, within reach of a thumb: log a set, hold for time
/// or say how it felt.
class SetPanel extends ConsumerWidget {
  const SetPanel({
    super.key,
    required this.logged,
    required this.exercise,
    required this.set,
    required this.restAfter,
  });

  final WorkoutExercise logged;
  final Exercise exercise;
  final LoggedSet set;

  /// Whether anything is left to rest for.
  final bool restAfter;

  String get _title {
    if (exercise.isCardio) return 'Cardio';
    if (set.warmup) return 'Warm-up';
    final sets = logged.sets.where((set) => !set.warmup).toList();
    return 'Set ${sets.indexWhere((s) => s.id == set.id) + 1} of ${sets.length}';
  }

  Future<void> _done(WidgetRef ref) async {
    tapFeedback();
    final wantsRest = ref.read(profileProvider).restTimer;
    await ref.read(activeWorkoutProvider.notifier).setDone(set, done: true);
    if (wantsRest && restAfter && !set.warmup && !exercise.isCardio) {
      ref.read(restProvider.notifier).start(logged.target.rest);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.pal;
    final unit = ref.watch(profileProvider.select((p) => p.unit));
    final log = ref.read(activeWorkoutProvider.notifier);
    final missing = needsWeight(exercise, set);
    final load = loadText(exercise, set.weightKg, unit);
    final timed = exercise.measure == Measure.seconds;
    final step = timed ? 5 : 1;
    final word = measureWord(exercise.measure, set.reps);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(_title, style: context.text.titleSmall)),
            if (exercise.usesWeight)
              TextButton.icon(
                onPressed: () => editWeight(context, ref, logged, set),
                style: TextButton.styleFrom(
                  foregroundColor: missing ? c.accentText : c.ink,
                  padding: const EdgeInsets.only(left: 12),
                ),
                iconAlignment: IconAlignment.end,
                icon: Icon(
                  missing ? Icons.add : Icons.edit_outlined,
                  size: 19,
                  color: missing ? c.accentText : c.soft,
                ),
                label: Text(
                  missing ? 'Set weight' : load ?? 'Add weight',
                ),
              )
            else
              const SizedBox(height: 48),
          ],
        ),
        Row(
          children: [
            _Round(
              icon: Icons.remove,
              label: 'Fewer $word',
              onTap: set.reps > step
                  ? () => log.changeReps(set, set.reps - step)
                  : null,
            ),
            Expanded(
              child: Semantics(
                button: true,
                label: '${set.reps} $word',
                excludeSemantics: true,
                child: InkWell(
                  onTap: () => editReps(context, ref, logged, set),
                  borderRadius: BorderRadius.circular(12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text('${set.reps}', style: context.text.figure),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          exercise.unilateral ? '$word each side' : word,
                          style: context.text.bodyMedium
                              ?.copyWith(color: c.soft),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            _Round(
              icon: Icons.add,
              label: 'More $word',
              onTap: () => log.changeReps(set, set.reps + step),
            ),
          ],
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: missing
              ? () => editWeight(context, ref, logged, set)
              : timed
                  ? () => _hold(context, ref)
                  : () => _done(ref),
          child: Text(
            missing
                ? 'Choose a weight'
                : timed
                    ? 'Start ${set.reps} seconds'
                    : 'Done',
          ),
        ),
      ],
    );
  }

  /// Times a hold, then logs how long it really was.
  Future<void> _hold(BuildContext context, WidgetRef ref) async {
    final seconds = await Navigator.of(context, rootNavigator: true).push<int>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (context) =>
            HoldTimer(title: exercise.name, seconds: set.reps),
      ),
    );
    if (seconds == null) return;
    final log = ref.read(activeWorkoutProvider.notifier);
    await log.changeReps(set, seconds);
    await log.setDone(set.withReps(seconds), done: true);
    if (ref.read(profileProvider).restTimer && restAfter) {
      ref.read(restProvider.notifier).start(logged.target.rest);
    }
  }
}

class _Round extends StatelessWidget {
  const _Round({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: label,
        onPressed: onTap == null
            ? null
            : () {
                tapFeedback();
                onTap!();
              },
        icon: Icon(icon, size: 28),
        style: IconButton.styleFrom(
          backgroundColor: context.pal.control,
          disabledBackgroundColor: context.pal.control,
          fixedSize: const Size(64, 56),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      );
}

/// Asks how the last sets felt. The answer steers the next session.
class EffortPanel extends ConsumerWidget {
  const EffortPanel({super.key, required this.logged, required this.onNext});

  final WorkoutExercise logged;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('How hard was the last set?',
                    style: context.text.titleMedium),
              ),
              TextButton(
                onPressed: onNext,
                style: TextButton.styleFrom(foregroundColor: context.pal.soft),
                child: const Text('Not sure'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final effort in Effort.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ElevatedButton(
                onPressed: () async {
                  tapFeedback();
                  await ref
                      .read(activeWorkoutProvider.notifier)
                      .setEffort(logged, effort);
                  onNext();
                },
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 12),
                ),
                child: Row(
                  children: [
                    Text(effort.label),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        effort.detail,
                        textAlign: TextAlign.right,
                        style: context.text.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
}

/// Counts down a plank or a carry. Closes with the seconds that were held, or
/// with null when it was cancelled.
class HoldTimer extends ConsumerStatefulWidget {
  const HoldTimer({super.key, required this.title, required this.seconds});

  final String title;
  final int seconds;

  /// Time to put the phone down and get into position.
  static const getReady = 5;

  @override
  ConsumerState<HoldTimer> createState() => _HoldTimerState();
}

class _HoldTimerState extends ConsumerState<HoldTimer> {
  late final DateTime _start =
      _now().add(const Duration(seconds: HoldTimer.getReady));
  late final Timer _tick;

  DateTime _now() => ref.read(servicesProvider).now();

  double get _elapsed => _now().difference(_start).inMilliseconds / 1000;

  @override
  void initState() {
    super.initState();
    _start;
    _tick = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (_elapsed >= widget.seconds) {
        _tick.cancel();
        unawaited(buzz());
        Navigator.pop(context, widget.seconds);
      } else {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final elapsed = _elapsed;
    final ready = elapsed < 0;
    final left = ready ? (-elapsed).ceil() : (widget.seconds - elapsed).ceil();
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Text(
                ready ? 'Get into position' : 'Hold',
                textAlign: TextAlign.center,
                style: context.text.titleLarge,
              ),
              FittedBox(
                child: Text(
                  '$left',
                  style: context.text.displayLarge?.copyWith(
                    fontSize: 200,
                    color: ready ? context.pal.soft : context.pal.ink,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  minHeight: 8,
                  value: ready
                      ? 0
                      : (elapsed / widget.seconds).clamp(0, 1).toDouble(),
                ),
              ),
              const Spacer(),
              FilledButton(
                onPressed: ready
                    ? null
                    : () => Navigator.pop(context, elapsed.round().clamp(1, 999)),
                child: Text(
                  ready
                      ? 'Starts in $left'
                      : 'Stop at ${clock(elapsed.floor().clamp(0, 999))}',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
