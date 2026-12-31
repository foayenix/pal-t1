import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/pal_theme.dart';
import '../../core/utils/body.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/body_map.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/rows.dart';
import '../../models/equipment.dart';
import '../../models/muscle.dart';
import '../../models/plan.dart';
import '../../models/profile.dart';
import '../../providers/providers.dart';
import '../../services/training/plan_builder.dart';
import '../../services/training/volume.dart';
import '../../services/training/week_templates.dart';
import '../plan/day_card.dart';
import '../you/body_sheets.dart';
import '../you/reminder_sheet.dart';
import 'week_draft.dart';

typedef ProfileEdit = void Function(Profile Function(Profile profile) edit);

/// Who trains, and how the numbers and drawings should look.
class YouStep extends StatelessWidget {
  const YouStep({
    super.key,
    required this.profile,
    required this.onEdit,
    required this.bodyKg,
    required this.onWeight,
  });

  final Profile profile;
  final ProfileEdit onEdit;
  final double? bodyKg;
  final ValueChanged<double> onWeight;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'Name, height and weight are up to you. They stay on this phone.',
        style: context.text.bodyMedium?.copyWith(color: context.pal.soft),
      ),
      const SizedBox(height: 14),
      NameField(
        name: profile.name,
        onChanged: (name) => onEdit((p) => p.copyWith(name: name)),
      ),
      const SizedBox(height: 12),
      Segmented(
        values: WeightUnit.values,
        selected: profile.unit,
        label: (unit) => switch (unit) {
          WeightUnit.kg => 'Kilograms',
          WeightUnit.lb => 'Pounds',
        },
        onChanged: (unit) => onEdit((p) => p.copyWith(unit: unit)),
      ),
      const SizedBox(height: 12),
      RowGroup([
        LinkRow(
          title: 'Height',
          value: profile.heightCm == null
              ? 'Add'
              : heightText(profile.heightCm!, profile.unit),
          onTap: () async {
            final cm = await askHeight(
              context,
              cm: profile.heightCm,
              unit: profile.unit,
            );
            if (cm != null) {
              onEdit((p) => p.copyWith(heightCm: () => cm == 0 ? null : cm));
            }
          },
        ),
        LinkRow(
          title: 'Weight',
          value: bodyKg == null ? 'Add' : bodyWeightText(bodyKg!, profile.unit),
          onTap: () async {
            final kg = await askWeight(
              context,
              title: 'Your weight',
              kg: bodyKg,
              unit: profile.unit,
            );
            if (kg != null) onWeight(kg);
          },
        ),
      ]),
      const SectionTitle('Body in the drawings', top: 26),
      FigureChoice(
        selected: profile.figure,
        onChanged: (figure) => onEdit((p) => p.copyWith(figure: figure)),
      ),
    ],
  );
}

class GoalStep extends StatelessWidget {
  const GoalStep({super.key, required this.profile, required this.onEdit});

  final Profile profile;
  final ProfileEdit onEdit;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final goal in Goal.values)
        ChoiceRow(
          title: goal.label,
          detail: goal.detail,
          selected: profile.goal == goal,
          onTap: () => onEdit((p) => p.copyWith(goal: goal)),
        ),
    ],
  );
}

class ExperienceChoice extends StatelessWidget {
  const ExperienceChoice({
    super.key,
    required this.profile,
    required this.onEdit,
  });

  final Profile profile;
  final ProfileEdit onEdit;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final experience in Experience.values)
        ChoiceRow(
          title: experience.label,
          detail: experience.detail,
          selected: profile.experience == experience,
          onTap: () => onEdit((p) => p.copyWith(experience: experience)),
        ),
    ],
  );
}

/// Two drawings to choose from. It changes nothing but the pictures.
class FigureChoice extends StatelessWidget {
  const FigureChoice({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final BodyFigure selected;
  final ValueChanged<BodyFigure> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Row(
      children: [
        for (final figure in BodyFigure.values) ...[
          if (figure != BodyFigure.values.first) const SizedBox(width: 10),
          Expanded(
            child: Semantics(
              button: true,
              selected: figure == selected,
              inMutuallyExclusiveGroup: true,
              label: figure == BodyFigure.male ? 'Male' : 'Female',
              excludeSemantics: true,
              onTap: () => onChanged(figure),
              child: Material(
                color: c.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: figure == selected ? c.accent : c.line,
                    width: figure == selected ? 2 : 1,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => onChanged(figure),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    // One is wider than the other and shrinks more on a narrow
                    // phone, so the cards need a height of their own.
                    child: SizedBox(
                      height: 128,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: BodyMap(
                          height: 128,
                          figure: figure,
                          label: '',
                          levels: const {},
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class PlaceStep extends ConsumerWidget {
  const PlaceStep({super.key, required this.profile, required this.onEdit});

  final Profile profile;
  final ProfileEdit onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(libraryProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final access in GymAccess.values)
          ChoiceRow(
            title: access.label,
            detail: access.detail,
            selected: profile.access == access,
            onTap: () => onEdit(
              (p) => p.copyWith(
                access: access,
                equipment: switch (access) {
                  GymAccess.gym => library.allEquipmentIds,
                  // Starts empty, but keeps an earlier list.
                  GymAccess.home =>
                    p.access == GymAccess.home ? p.equipment : const {},
                  GymAccess.none => const {},
                },
              ),
            ),
          ),
        if (profile.access == GymAccess.home) ...[
          const SectionTitle('What do you have?', top: 18),
          EquipmentChips(
            selected: profile.equipment,
            onChanged: (ids) => onEdit((p) => p.copyWith(equipment: ids)),
          ),
        ],
      ],
    );
  }
}

/// Everything PAL knows as buttons, common home equipment first.
class EquipmentChips extends ConsumerStatefulWidget {
  const EquipmentChips({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;

  @override
  ConsumerState<EquipmentChips> createState() => _EquipmentChipsState();
}

class _EquipmentChipsState extends ConsumerState<EquipmentChips> {
  late bool _all = ref
      .read(libraryProvider)
      .equipment
      .any((e) => !e.home && widget.selected.contains(e.id));

  @override
  Widget build(BuildContext context) {
    final equipment = ref.watch(libraryProvider).equipment;
    Widget chips(Iterable<Equipment> list) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final item in list)
          ToggleChip(
            label: item.name,
            selected: widget.selected.contains(item.id),
            onTap: () => widget.onChanged(
              widget.selected.contains(item.id)
                  ? widget.selected.difference({item.id})
                  : {...widget.selected, item.id},
            ),
          ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        chips(equipment.where((item) => item.home)),
        if (_all) ...[
          const SizedBox(height: 20),
          chips(equipment.where((item) => !item.home)),
        ] else
          TextButton(
            onPressed: () => setState(() => _all = true),
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            child: const Text('Show machines too'),
          ),
      ],
    );
  }
}

class DaysStep extends StatelessWidget {
  const DaysStep({
    super.key,
    required this.weekdays,
    required this.minutes,
    required this.onDays,
    required this.onMinutes,
    required this.remindAt,
    required this.onRemind,
  });

  final List<int> weekdays;
  final int minutes;
  final ValueChanged<List<int>> onDays;
  final ValueChanged<int> onMinutes;

  /// When the phone reminds of these days, or null.
  final int? remindAt;
  final ValueChanged<bool> onRemind;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          for (var weekday = 1; weekday <= 7; weekday++) ...[
            if (weekday > 1) const SizedBox(width: 6),
            Expanded(child: _day(context, weekday)),
          ],
        ],
      ),
      const SizedBox(height: 14),
      Text(switch (weekdays.length) {
        1 => 'One day is a start. Two gives clearly better results.',
        2 =>
          'Two days train everything twice when each covers the whole '
              'body.',
        3 => 'Three days fits most lives, and is plenty for most people.',
        4 => 'Four days leaves room to train every area twice.',
        5 =>
          'Five days works when you sleep and eat well. Four that you '
              'always make beat five that you skip.',
        _ => 'Six days asks a lot. Take this only when you do it already.',
      }, style: context.text.bodyMedium),
      const SectionTitle('Time for one workout'),
      Segmented(
        values: const [30, 45, 60, 75, 90],
        selected: minutes,
        label: (value) => '$value min',
        onChanged: onMinutes,
      ),
      const SizedBox(height: 22),
      RowGroup([
        SwitchRow(
          title: 'Remind me on these days',
          detail: remindAt == null
              ? 'And again when I miss one'
              : 'At ${clockTime(context, remindAt!)}. You can change the time '
                    'under You.',
          value: remindAt != null,
          onChanged: onRemind,
        ),
      ]),
    ],
  );

  Widget _day(BuildContext context, int weekday) {
    final c = context.pal;
    final on = weekdays.contains(weekday);
    return Semantics(
      button: true,
      checked: on,
      label: weekdayName(weekday),
      excludeSemantics: true,
      onTap: () => _toggle(context, weekday),
      child: Material(
        color: on ? c.ink : c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: on ? c.ink : c.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _toggle(context, weekday),
          child: SizedBox(
            height: 60,
            child: Center(
              child: Text(
                weekdayShort(weekday),
                maxLines: 1,
                textScaler: MediaQuery.textScalerOf(context)
                    .clamp(maxScaleFactor: 1.2),
                style: context.text.labelMedium?.copyWith(
                  color: on ? c.background : c.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _toggle(BuildContext context, int weekday) {
    if (weekdays.contains(weekday)) {
      if (weekdays.length == 1) {
        showNote(context, 'Keep at least one day.');
      } else {
        onDays([...weekdays]..remove(weekday));
      }
    } else if (weekdays.length == 6) {
      showNote(context, 'Keep one day free. Muscles grow when they rest.');
    } else {
      onDays([...weekdays, weekday]);
    }
  }
}

class SplitStep extends ConsumerWidget {
  const SplitStep({super.key, required this.week, required this.onChanged});

  final WeekDraft week;
  final ValueChanged<WeekDraft> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final templates = templatesFor(week.weekdays.length);
    final own = week.template == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, template) in templates.indexed)
          ChoiceRow(
            title: i == 0 ? '${template.name} (suggested)' : template.name,
            detail: template.detail,
            selected: week.template == i,
            onTap: () => onChanged(WeekDraft.template(week.weekdays, i)),
          ),
        ChoiceRow(
          title: 'My own split',
          detail: 'Choose what each day trains',
          selected: own,
          onTap: () => onChanged(week.asOwn()),
        ),
        const SizedBox(height: 8),
        if (own) ...[
          OrderRemark(
            week: week,
            onReorder: (order) => onChanged(week.reorder(order)),
          ),
          for (final (i, weekday) in week.weekdays.indexed) ...[
            SectionTitle(weekdayName(weekday), top: 18),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final group in MuscleGroup.values)
                  ToggleChip(
                    label: group.label,
                    selected: week.groups[i].contains(group),
                    onTap: () => onChanged(week.toggle(i, group)),
                  ),
              ],
            ),
          ],
          _Missing(week: week),
        ] else
          for (final focus in week.week)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 104,
                    child: Text(
                      weekdayName(focus.weekday),
                      style: context.text.bodyMedium?.copyWith(
                        color: context.pal.soft,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(focus.name, style: context.text.titleMedium),
                  ),
                ],
              ),
            ),
      ],
    );
  }
}

/// Says when the same area is trained on two days in a row, and offers an
/// order with more rest in between.
class OrderRemark extends StatelessWidget {
  const OrderRemark({super.key, required this.week, required this.onReorder});

  final WeekDraft week;
  final ValueChanged<List<int>> onReorder;

  @override
  Widget build(BuildContext context) {
    final clashes = <String>[];
    for (var i = 0; i < week.weekdays.length; i++) {
      for (var j = 0; j < week.weekdays.length; j++) {
        if (i == j || !isNextDay(week.weekdays[i], week.weekdays[j])) continue;
        final shared = [
          for (final group in week.groups[i])
            if (group != MuscleGroup.core && week.groups[j].contains(group))
              group.label.toLowerCase(),
        ];
        if (shared.isEmpty) continue;
        clashes.add(
          '${weekdayName(week.weekdays[i])} and '
          '${weekdayName(week.weekdays[j])} both train ${joinWords(shared)}.',
        );
      }
    }
    if (clashes.isEmpty) return const SizedBox.shrink();
    final better = betterOrder(week.weekdays, week.groups);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Remark(
        '${clashes.join(' ')} '
        '${better == null ? 'That is one night of rest. It works because PAL '
                  'shares the sets of the week between the two days.' : 'Muscles '
                  'do better with a day in between. This order gives them one: '
                  '${better.map((i) => PlanDay.nameFor(week.groups[i])).join(', ')}.'}',
        caution: true,
        action: better == null
            ? null
            : TextButton(
                onPressed: () => onReorder(better),
                child: const Text('Use this order'),
              ),
      ),
    );
  }
}

class _Missing extends StatelessWidget {
  const _Missing({required this.week});

  final WeekDraft week;

  @override
  Widget build(BuildContext context) {
    final trained = {for (final groups in week.groups) ...groups};
    final missing = [
      for (final group in MuscleGroup.values)
        // Squats and deadlifts cover these two well enough to start with.
        if (group != MuscleGroup.core &&
            group != MuscleGroup.glutes &&
            !trained.contains(group))
          group.label.toLowerCase(),
    ];
    if (missing.isEmpty || trained.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Remark(
        'No day trains ${joinWords(missing)}. That is fine if you mean it.',
      ),
    );
  }
}

class PreviewStep extends ConsumerWidget {
  const PreviewStep({
    super.key,
    required this.plan,
    required this.profile,
    required this.replaces,
  });

  final Plan plan;
  final Profile profile;

  /// Whether there is a plan already that this one takes the place of.
  final bool replaces;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(libraryProvider);
    final sets = weeklyPlanSets(plan, library);
    final (low, _) = weeklyRange(profile.experience);
    final compound = plan.days
        .expand((day) => day.items)
        .where((item) => library.exercise(item.exerciseId)!.compound)
        .length;
    final all = plan.days.expand((day) => day.items).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WithPicture(
          text: Text(
            '$compound of $all exercises are compound lifts. They train '
            'several muscles at once, so they come first.',
            style: context.text.bodyMedium,
          ),
          picture: BodyMap(
            height: 150,
            figure: profile.figure,
            label: 'What this week trains',
            levels: {
              for (final entry in sets.entries)
                entry.key: (entry.value / low).clamp(0, 1).toDouble(),
            },
          ),
        ),
        const SizedBox(height: 20),
        if (replaces)
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: Remark(
              'This takes the place of your current plan and the changes you '
              'made to it. Your history stays, and so do the weights of '
              'exercises you did before.',
            ),
          ),
        for (final day in plan.days) DayCard(day: day),
        const SizedBox(height: 6),
        Text(
          replaces
              ? 'You can change every exercise later.'
              : 'You can change every exercise later. The first workout has no '
                    'weights yet: you choose them, and PAL takes over from there.',
          style: context.text.bodySmall,
        ),
      ],
    );
  }
}
