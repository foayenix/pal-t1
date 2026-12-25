import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/exercise_text.dart';
import '../../core/widgets/common.dart';
import '../../models/exercise.dart';
import '../../models/muscle.dart';
import '../../providers/providers.dart';

/// Lets the person search every exercise. [first] opens on those areas.
Future<Exercise?> pickExercise(
  BuildContext context, {
  Set<MuscleGroup> first = const {},
  Set<String> exclude = const {},
}) => Navigator.of(context, rootNavigator: true).push<Exercise>(
  MaterialPageRoute(
    fullscreenDialog: true,
    builder: (context) => _ExercisePicker(first: first, exclude: exclude),
  ),
);

class _ExercisePicker extends ConsumerStatefulWidget {
  const _ExercisePicker({required this.first, required this.exclude});

  final Set<MuscleGroup> first;
  final Set<String> exclude;

  @override
  ConsumerState<_ExercisePicker> createState() => _ExercisePickerState();
}

class _ExercisePickerState extends ConsumerState<_ExercisePicker> {
  late final Set<MuscleGroup> _groups = {...widget.first};
  String _query = '';
  bool _everything = false;

  @override
  Widget build(BuildContext context) {
    final trainer = ref.watch(trainerProvider);
    final matches =
        [
          for (final exercise in trainer.library.exercises)
            if (!widget.exclude.contains(exercise.id) &&
                (_everything || trainer.canDo(exercise)) &&
                exercise.matches(_query) &&
                // A search looks everywhere, whatever area is picked.
                (_query.isNotEmpty ||
                    _groups.isEmpty ||
                    exercise.primaryGroups.any(_groups.contains)))
              exercise,
        ]..sort((a, b) {
          if (a.compound != b.compound) return a.compound ? -1 : 1;
          final byRank = b.rank.compareTo(a.rank);
          return byRank != 0 ? byRank : a.name.compareTo(b.name);
        });
    return Scaffold(
      appBar: AppBar(title: const Text('Choose an exercise')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(pagePadding, 4, pagePadding, 10),
            child: TextField(
              onChanged: (value) => setState(() => _query = value.trim()),
              textInputAction: TextInputAction.search,
              style: context.text.bodyLarge,
              decoration: const InputDecoration(
                hintText: 'Search by name or muscle',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          SizedBox(
            height: 52 * MediaQuery.textScalerOf(context).scale(1).clamp(1, 2),
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: pagePadding),
              children: [
                for (final group in MuscleGroup.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ToggleChip(
                      label: group.label,
                      selected: _groups.contains(group),
                      onTap: () => setState(() {
                        if (!_groups.remove(group)) _groups.add(group);
                      }),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: EdgeInsets.fromLTRB(
                pagePadding,
                10,
                pagePadding,
                MediaQuery.paddingOf(context).bottom + 24,
              ),
              itemCount: matches.length + 1,
              separatorBuilder: (_, _) => const Divider(),
              itemBuilder: (context, i) {
                if (i == matches.length) {
                  return SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Show what needs other equipment',
                      style: context.text.titleSmall,
                    ),
                    value: _everything,
                    onChanged: (value) => setState(() => _everything = value),
                  );
                }
                final exercise = matches[i];
                return InkWell(
                  onTap: () => Navigator.pop(context, exercise),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(exercise.name, style: context.text.titleMedium),
                        const SizedBox(height: 2),
                        Text(
                          exercise.isCardio
                              ? 'Cardio'
                              : '${exercise.compound ? 'Compound' : 'Isolation'}, '
                                    '${muscleText(exercise.primary)}',
                          style: context.text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
