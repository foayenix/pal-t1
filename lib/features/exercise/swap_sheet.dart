import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/exercise_text.dart';
import '../../core/widgets/common.dart';
import '../../models/exercise.dart';
import '../../providers/providers.dart';
import '../../services/training/swaps.dart';
import 'exercise_picker.dart';

typedef SwapChoice = ({Exercise exercise, bool inPlan});

/// Offers exercises that can take the place of [exercise].
Future<SwapChoice?> showSwapSheet(
  BuildContext context, {
  required Exercise exercise,
  required Set<String> exclude,
  bool offerPlan = false,
}) => showPalSheet<SwapChoice>(
  context,
  title: 'Instead of ${exercise.name}',
  builder: (context) =>
      _SwapList(exercise: exercise, exclude: exclude, offerPlan: offerPlan),
);

class _SwapList extends ConsumerStatefulWidget {
  const _SwapList({
    required this.exercise,
    required this.exclude,
    required this.offerPlan,
  });

  final Exercise exercise;
  final Set<String> exclude;
  final bool offerPlan;

  @override
  ConsumerState<_SwapList> createState() => _SwapListState();
}

class _SwapListState extends ConsumerState<_SwapList> {
  bool _inPlan = false;

  @override
  Widget build(BuildContext context) {
    final trainer = ref.watch(trainerProvider);
    final options = alternatives(
      widget.exercise,
      trainer.library,
      equipment: trainer.equipment,
      exclude: widget.exclude,
    ).take(6).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          options.isEmpty
              ? 'Nothing else in your equipment trains '
                    '${muscleText(widget.exercise.primary)}.'
              : 'These also train ${muscleText(widget.exercise.primary)}. The '
                    'closest match comes first.',
          style: context.text.bodySmall,
        ),
        if (widget.offerPlan)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              'Change it in my plan too',
              style: context.text.titleSmall,
            ),
            value: _inPlan,
            onChanged: (value) => setState(() => _inPlan = value),
          )
        else
          const SizedBox(height: 14),
        for (final other in options)
          ChoiceRow(
            title: other.name,
            detail:
                '${other.compound ? 'Compound' : 'Isolation'}, trains '
                '${muscleText(other.primary)}',
            selected: false,
            trailing: Icon(Icons.chevron_right, color: context.pal.soft),
            onTap: () =>
                Navigator.pop(context, (exercise: other, inPlan: _inPlan)),
          ),
        TextButton(
          onPressed: () async {
            final other = await pickExercise(
              context,
              first: widget.exercise.primaryGroups,
              exclude: widget.exclude,
            );
            if (other != null && context.mounted) {
              Navigator.pop(context, (exercise: other, inPlan: _inPlan));
            }
          },
          child: const Text('Search all exercises'),
        ),
      ],
    );
  }
}

/// Puts [next] in the place of [old] in a plan day, with sets and reps that
/// suit it.
Future<void> swapInPlan(
  WidgetRef ref,
  String dayId,
  Exercise old,
  Exercise next,
) {
  final builder = ref.read(trainerProvider).builder;
  return ref
      .read(planProvider.notifier)
      .editDay(
        dayId,
        (day) => day.copyWith(
          items: [
            for (final item in day.items)
              item.exerciseId == old.id
                  ? builder.itemFor(next, sets: item.sets)
                  : item,
          ],
        ),
      );
}
