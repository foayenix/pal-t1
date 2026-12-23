import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/exercise_text.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../models/library.dart';
import '../../models/workout.dart';
import '../../providers/providers.dart';
import '../exercise/exercise_picker.dart';
import 'action_panel.dart';
import 'exercise_page.dart';
import 'rest_bar.dart';

/// Opens the running workout at one exercise, wherever the person is now.
void openWorkoutAt(BuildContext context, String exerciseId) {
  final router = GoRouter.of(context)..go('/today');
  unawaited(router.push('/workout?exercise=$exerciseId'));
}

/// The running workout, one exercise per page and an overview at the end.
class WorkoutScreen extends ConsumerStatefulWidget {
  const WorkoutScreen({super.key, this.exerciseId});

  /// Open here instead of at the first exercise that is not finished.
  final String? exerciseId;

  @override
  ConsumerState<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends ConsumerState<WorkoutScreen> {
  PageController? _pages;
  int _page = 0;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _keepAwake(true);
  }

  @override
  void dispose() {
    _keepAwake(false);
    _pages?.dispose();
    super.dispose();
  }

  void _keepAwake(bool on) =>
      unawaited(WakelockPlus.toggle(enable: on).catchError((Object _) {}));

  PageController _controller(Workout workout) {
    if (_pages != null) return _pages!;
    var open = workout.exercises
        .indexWhere((e) => e.exerciseId == widget.exerciseId);
    if (open < 0) open = workout.exercises.indexWhere((e) => !e.finished);
    _page = open < 0 ? workout.exercises.length : open;
    return _pages = PageController(initialPage: _page);
  }

  void _goTo(int page) {
    if (!mounted) return;
    unawaited(_pages!.animateToPage(
      page,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    ));
  }

  /// The next exercise with sets left, or the overview.
  void _goOn() {
    final exercises = ref.read(activeWorkoutProvider).value!.exercises;
    var next = exercises.indexWhere((e) => !e.finished, _page + 1);
    if (next < 0) next = exercises.indexWhere((e) => !e.finished);
    _goTo(next < 0 ? exercises.length : next);
  }

  Future<void> _finish(Workout workout) async {
    final open = workout.exercises
        .expand((exercise) => exercise.sets)
        .where((set) => !set.done && !set.warmup)
        .length;
    if (workout.setsDone == 0) {
      if (await confirm(
            context,
            title: 'Leave without saving?',
            text: 'No set is done yet, so there is nothing to keep.',
            yes: 'Leave',
          ) &&
          mounted) {
        await _discard();
      }
      return;
    }
    if (open > 0 &&
        !await confirm(
          context,
          title: 'Finish now?',
          text: '${plural(open, 'set')} ${open == 1 ? 'is' : 'are'} not done. '
              'PAL keeps the ones you did.',
          yes: 'Finish',
        )) {
      return;
    }
    if (!mounted) return;
    _leaving = true;
    ref.read(restProvider.notifier).stop();
    final id = await ref.read(activeWorkoutProvider.notifier).finish();
    if (mounted) context.pushReplacement('/workout/done/$id');
  }

  Future<void> _discard() async {
    _leaving = true;
    ref.read(restProvider.notifier).stop();
    await ref.read(activeWorkoutProvider.notifier).discard();
    if (mounted) context.pop();
  }

  Future<void> _add() async {
    final workout = ref.read(activeWorkoutProvider).value!;
    final plan = ref.read(planProvider).value;
    final exercise = await pickExercise(
      context,
      first: {...?plan?.dayById(workout.planDayId)?.groups},
      exclude: {for (final e in workout.exercises) e.exerciseId},
    );
    if (exercise == null) return;
    await ref.read(activeWorkoutProvider.notifier).add(exercise.id);
    _goTo(workout.exercises.length);
  }

  @override
  Widget build(BuildContext context) {
    final workout = ref.watch(activeWorkoutProvider).value;
    if (workout == null || _leaving) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final controller = _controller(workout);
    final count = workout.exercises.length;
    if (_page > count) _page = count;
    final current = _page < count ? workout.exercises[_page] : null;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back, the workout stays open',
          icon: const Icon(Icons.keyboard_arrow_down, size: 30),
          onPressed: () => context.pop(),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                workout.name,
                overflow: TextOverflow.ellipsis,
                style: context.text.titleMedium,
              ),
            ),
            _Elapsed(since: workout.startedAt),
          ],
        ),
        actions: [
          PopupMenuButton<VoidCallback>(
            tooltip: 'More',
            onSelected: (action) => action(),
            itemBuilder: (context) => [
              PopupMenuItem(value: _add, child: const Text('Add an exercise')),
              if (current != null &&
                  current.workingSets.isEmpty)
                PopupMenuItem(
                  value: () =>
                      ref.read(activeWorkoutProvider.notifier).remove(current),
                  child: const Text('Skip this exercise'),
                ),
              PopupMenuItem(
                value: () => _finish(workout),
                child: const Text('Finish workout'),
              ),
              PopupMenuItem(
                value: () async {
                  if (await confirm(
                    context,
                    title: 'Delete this workout?',
                    text: 'The sets you did today are lost.',
                    yes: 'Delete',
                    danger: true,
                  )) {
                    await _discard();
                  }
                },
                child: Text('Delete this workout',
                    style: TextStyle(color: context.pal.danger)),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            _Segments(workout: workout, page: _page, onTap: _goTo),
            Expanded(
              child: PageView(
                controller: controller,
                onPageChanged: (page) => setState(() => _page = page),
                children: [
                  for (final exercise in workout.exercises)
                    ExercisePage(
                      key: ValueKey(exercise.id),
                      workout: workout,
                      logged: exercise,
                    ),
                  _Overview(workout: workout, onOpen: _goTo, onAdd: _add),
                ],
              ),
            ),
            _panel(workout, current),
          ],
        ),
      ),
    );
  }

  Widget _panel(Workout workout, WorkoutExercise? current) {
    final library = ref.watch(libraryProvider);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.pal.surface,
        border: Border(top: BorderSide(color: context.pal.line)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.4,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const RestBar(),
              _action(workout, current, library),
            ],
          ),
        ),
      ),
    );
  }

  Widget _action(Workout workout, WorkoutExercise? current, Library library) {
    if (current == null) {
      return FilledButton(
        onPressed: () => _finish(workout),
        child: const Text('Finish workout'),
      );
    }
    final exercise = library.exercise(current.exerciseId)!;
    final next = current.nextSet;
    if (next != null) {
      final left = workout.exercises
          .expand((e) => e.sets)
          .where((set) => !set.done)
          .length;
      return SetPanel(
        logged: current,
        exercise: exercise,
        set: next,
        restAfter: left > 1,
      );
    }
    if (current.effort == null && !exercise.isCardio) {
      return EffortPanel(logged: current, onNext: _goOn);
    }
    final after = workout.exercises.skip(_page + 1);
    final following = after.where((e) => !e.finished).firstOrNull ??
        workout.exercises.where((e) => !e.finished).firstOrNull;
    return FilledButton(
      onPressed: _goOn,
      child: Text(
        following == null
            ? 'To the overview'
            : 'Next: ${library.exercise(following.exerciseId)?.name}',
        textAlign: TextAlign.center,
      ),
    );
  }
}

class _Elapsed extends ConsumerStatefulWidget {
  const _Elapsed({required this.since});

  final DateTime since;

  @override
  ConsumerState<_Elapsed> createState() => _ElapsedState();
}

class _ElapsedState extends ConsumerState<_Elapsed> {
  late final Timer _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(
        const Duration(seconds: 15), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text(
        duration(ref.read(servicesProvider).now().difference(widget.since)),
        style: context.text.bodySmall,
      );
}

/// One bar per exercise. Tap to jump.
class _Segments extends ConsumerWidget {
  const _Segments({
    required this.workout,
    required this.page,
    required this.onTap,
  });

  final Workout workout;
  final int page;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.pal;
    final library = ref.watch(libraryProvider);
    Widget bar(int index, double done, String label) => Expanded(
          child: Semantics(
            button: true,
            selected: index == page,
            label: label,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onTap(index),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 2.5, vertical: 11),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: SizedBox(
                    height: 6,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ColoredBox(color: index == page ? c.faint : c.line),
                        FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: done,
                          child: ColoredBox(color: done == 1 ? c.good : c.accent),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: pagePadding - 2.5),
      child: Row(
        children: [
          for (final (i, exercise) in workout.exercises.indexed)
            bar(
              i,
              exercise.sets.isEmpty
                  ? 0
                  : exercise.sets.where((set) => set.done).length /
                      exercise.sets.length,
              library.exercise(exercise.exerciseId)?.name ?? '',
            ),
          SizedBox(
            width: 40,
            child: IconButton(
              tooltip: 'Overview',
              visualDensity: VisualDensity.compact,
              onPressed: () => onTap(workout.exercises.length),
              icon: Icon(
                Icons.list,
                size: 22,
                color: page == workout.exercises.length ? c.ink : c.soft,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Overview extends ConsumerWidget {
  const _Overview({
    required this.workout,
    required this.onOpen,
    required this.onAdd,
  });

  final Workout workout;
  final ValueChanged<int> onOpen;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.pal;
    final library = ref.watch(libraryProvider);
    final unit = ref.watch(profileProvider.select((p) => p.unit));
    final empty = workout.exercises.isEmpty;
    return ListView(
      padding: const EdgeInsets.fromLTRB(pagePadding, 10, pagePadding, 24),
      children: [
        Text(
          empty ? 'Add your first exercise' : 'Overview',
          style: context.text.headlineMedium,
        ),
        const SizedBox(height: 8),
        if (empty)
          Text(
            'Pick one from the list, or scan a machine and add it from there.',
            style: context.text.bodyMedium,
          ),
        for (final (i, logged) in workout.exercises.indexed) ...[
          if (i > 0) const Divider(),
          InkWell(
            onTap: () => onOpen(i),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 13),
              child: Row(
                children: [
                  Icon(
                    logged.finished
                        ? Icons.check_circle
                        : Icons.circle_outlined,
                    color: logged.finished ? c.good : c.faint,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          library.exercise(logged.exerciseId)!.name,
                          style: context.text.titleMedium,
                        ),
                        Text(
                          logged.workingSets.isEmpty
                              ? 'Not started'
                              : setsText(
                                  library.exercise(logged.exerciseId)!,
                                  logged.workingSets,
                                  unit,
                                ),
                          style: context.text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        ElevatedButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.add),
          label: const Text('Add an exercise'),
        ),
        const SizedBox(height: 10),
        ElevatedButton.icon(
          onPressed: () => context.push('/scan'),
          icon: const Icon(Icons.photo_camera_outlined),
          label: const Text('Scan a machine'),
        ),
      ],
    );
  }
}
