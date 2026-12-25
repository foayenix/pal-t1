import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/exercise_text.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../models/exercise.dart';
import '../../models/plan.dart';
import '../../providers/providers.dart';
import '../../services/training/trainer.dart';
import '../exercise/exercise_picker.dart';
import '../exercise/swap_sheet.dart';
import 'day_card.dart';

/// Changes one day of the plan: which exercises, how much, in what order.
class DayScreen extends ConsumerWidget {
  const DayScreen({super.key, required this.id});

  final String id;

  Future<void> _edit(WidgetRef ref, List<PlanItem> items) => ref
      .read(planProvider.notifier)
      .editDay(id, (day) => day.copyWith(items: items));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(planProvider).value;
    final day = plan?.dayById(id);
    if (plan == null || day == null) return Scaffold(appBar: AppBar());
    final library = ref.watch(libraryProvider);
    final better = compoundFirst(day.items, library);
    return Scaffold(
      appBar: AppBar(
        actions: [
          TextButton(
            onPressed: () => _move(context, ref, plan, day),
            child: const Text('Move to another day'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: pagePadding),
            sliver: SliverList.list(
              children: [
                Text(
                  weekdayName(day.weekday),
                  style: context.text.titleSmall?.copyWith(
                    color: context.pal.accentText,
                  ),
                ),
                const SizedBox(height: 2),
                Semantics(
                  header: true,
                  child: Text(day.name, style: context.text.headlineLarge),
                ),
                const SizedBox(height: 4),
                Text(
                  day.items.isEmpty
                      ? 'No exercises yet'
                      : '${plural(day.items.length, 'exercise')}, about '
                            '${dayMinutes(day, ref)} min',
                  style: context.text.bodySmall,
                ),
                if (day.focus != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Remark(day.focus!),
                  ),
                if (better != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Remark(
                      'Compound lifts work best first, before the smaller '
                      'muscles in them are tired.',
                      caution: true,
                      action: TextButton(
                        onPressed: () => _edit(ref, better),
                        child: const Text('Put compound lifts first'),
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
              ],
            ),
          ),
          SliverReorderableList(
            itemCount: day.items.length,
            onReorderItem: (from, to) {
              final items = [...day.items];
              items.insert(to, items.removeAt(from));
              _edit(ref, items);
            },
            itemBuilder: (context, i) => _ItemRow(
              key: ValueKey('${day.items[i].exerciseId}$i'),
              index: i,
              item: day.items[i],
              exercise: library.exercise(day.items[i].exerciseId)!,
              onTap: () => _open(context, ref, day, i),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              pagePadding,
              16,
              pagePadding,
              MediaQuery.paddingOf(context).bottom + 32,
            ),
            sliver: SliverList.list(
              children: [
                ElevatedButton.icon(
                  onPressed: () => _add(context, ref, day),
                  icon: const Icon(Icons.add),
                  label: const Text('Add an exercise'),
                ),
                if (day.items.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Text(
                      'Tap an exercise to change it. Drag the handle to change '
                      'the order.',
                      textAlign: TextAlign.center,
                      style: context.text.bodySmall,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _add(BuildContext context, WidgetRef ref, PlanDay day) async {
    final exercise = await pickExercise(
      context,
      first: day.groups.toSet(),
      exclude: {for (final item in day.items) item.exerciseId},
    );
    if (exercise == null) return;
    await _edit(ref, [
      ...day.items,
      ref.read(trainerProvider).builder.itemFor(exercise),
    ]);
  }

  Future<void> _open(
    BuildContext context,
    WidgetRef ref,
    PlanDay day,
    int index,
  ) async {
    final item = day.items[index];
    final exercise = ref.read(libraryProvider).exercise(item.exerciseId)!;
    final action = await showPalSheet<_ItemAction>(
      context,
      title: exercise.name,
      builder: (context) => _ItemSheet(dayId: id, exercise: exercise),
    );
    if (action == null || !context.mounted) return;
    switch (action) {
      case _ItemAction.explain:
        await context.push('/exercise/${exercise.id}');
      case _ItemAction.swap:
        final choice = await showSwapSheet(
          context,
          exercise: exercise,
          exclude: {for (final item in day.items) item.exerciseId},
        );
        if (choice != null) {
          await swapInPlan(ref, id, exercise, choice.exercise);
        }
      case _ItemAction.remove:
        await _edit(ref, [...day.items]..removeAt(index));
        if (context.mounted) {
          showNote(
            context,
            '${exercise.name} is out of this day.',
            undo: () => _edit(ref, day.items),
          );
        }
    }
  }

  Future<void> _move(
    BuildContext context,
    WidgetRef ref,
    Plan plan,
    PlanDay day,
  ) async {
    final weekday = await showPalSheet<int>(
      context,
      title: 'Move ${day.name}',
      builder: (context) => Column(
        children: [
          for (var weekday = 1; weekday <= 7; weekday++)
            if (weekday != day.weekday)
              ChoiceRow(
                title: weekdayName(weekday),
                detail: plan.days
                    .where((other) => other.weekday == weekday)
                    .map((other) => 'Trades places with ${other.name}')
                    .firstOrNull,
                selected: false,
                trailing: const SizedBox.shrink(),
                onTap: () => Navigator.pop(context, weekday),
              ),
        ],
      ),
    );
    if (weekday == null) return;
    await ref
        .read(planProvider.notifier)
        .edit(
          (plan) => plan.withDays([
            for (final other in plan.days)
              if (other.id == day.id)
                other.copyWith(weekday: weekday, focus: () => null)
              else if (other.weekday == weekday)
                other.copyWith(weekday: day.weekday, focus: () => null)
              else
                other,
          ]),
        );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({
    super.key,
    required this.index,
    required this.item,
    required this.exercise,
    required this.onTap,
  });

  final int index;
  final PlanItem item;
  final Exercise exercise;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: context.pal.background,
    child: InkWell(
      onTap: onTap,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: pagePadding, right: 8),
            child: Row(
              children: [
                SizedBox(
                  width: 28,
                  child: Text(
                    '${index + 1}',
                    style: context.text.column.copyWith(
                      color: context.pal.soft,
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(exercise.name, style: context.text.titleMedium),
                        const SizedBox(height: 2),
                        Text(
                          '${itemGoal(exercise, item)}'
                          '${exercise.compound ? ' • Compound' : ''}',
                          style: context.text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
                ReorderableDragStartListener(
                  index: index,
                  child: Semantics(
                    label: 'Drag to move ${exercise.name}',
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Icon(Icons.drag_handle, color: context.pal.soft),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(
            height: 1,
            indent: pagePadding,
            endIndent: pagePadding,
            color: context.pal.line,
          ),
        ],
      ),
    ),
  );
}

enum _ItemAction { explain, swap, remove }

/// Sets, reps and rest of one exercise. Changes are saved as they are made.
class _ItemSheet extends ConsumerWidget {
  const _ItemSheet({required this.dayId, required this.exercise});

  final String dayId;
  final Exercise exercise;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = ref
        .watch(planProvider)
        .value
        ?.dayById(dayId)
        ?.items
        .where((item) => item.exerciseId == exercise.id)
        .firstOrNull;
    if (item == null) return const SizedBox.shrink();
    void save(PlanItem next) => ref
        .read(planProvider.notifier)
        .editDay(
          dayId,
          (day) => day.copyWith(
            items: [
              for (final old in day.items)
                old.exerciseId == exercise.id ? next : old,
            ],
          ),
        );
    final step = exercise.measure == Measure.seconds ? 5 : 1;
    final (lowest, highest) = switch (exercise.measure) {
      Measure.reps => (1, 50),
      Measure.seconds => (5, 300),
      Measure.minutes => (1, 120),
    };
    final word = switch (exercise.measure) {
      Measure.reps => 'reps',
      Measure.seconds => 'seconds',
      Measure.minutes => 'minutes',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!exercise.isCardio)
          StepperRow(
            label: 'Sets',
            value: '${item.sets}',
            onLess: item.sets > 1
                ? () => save(item.copyWith(sets: item.sets - 1))
                : null,
            onMore: item.sets < 10
                ? () => save(item.copyWith(sets: item.sets + 1))
                : null,
          ),
        StepperRow(
          label: 'Fewest $word',
          value: '${item.repMin}',
          onLess: item.repMin - step >= lowest
              ? () => save(item.copyWith(repMin: item.repMin - step))
              : null,
          onMore: item.repMin + step <= item.repMax
              ? () => save(item.copyWith(repMin: item.repMin + step))
              : null,
        ),
        StepperRow(
          label: 'Most $word',
          value: '${item.repMax}',
          onLess: item.repMax - step >= item.repMin
              ? () => save(item.copyWith(repMax: item.repMax - step))
              : null,
          onMore: item.repMax + step <= highest
              ? () => save(item.copyWith(repMax: item.repMax + step))
              : null,
        ),
        if (!exercise.isCardio)
          StepperRow(
            label: 'Rest',
            value: clock(item.rest),
            onLess: item.rest > 30
                ? () => save(item.copyWith(rest: item.rest - 15))
                : null,
            onMore: item.rest < 420
                ? () => save(item.copyWith(rest: item.rest + 15))
                : null,
          ),
        const SizedBox(height: 14),
        ElevatedButton.icon(
          onPressed: () => Navigator.pop(context, _ItemAction.swap),
          icon: const Icon(Icons.swap_horiz),
          label: const Text('Swap for something else'),
        ),
        const SizedBox(height: 10),
        ElevatedButton.icon(
          onPressed: () => Navigator.pop(context, _ItemAction.explain),
          icon: const Icon(Icons.menu_book_outlined),
          label: const Text('How to do it'),
        ),
        const SizedBox(height: 4),
        TextButton(
          onPressed: () => Navigator.pop(context, _ItemAction.remove),
          child: Text(
            'Remove from this day',
            style: TextStyle(color: context.pal.danger),
          ),
        ),
      ],
    );
  }
}
