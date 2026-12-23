import '../../models/muscle.dart';
import '../../models/plan.dart';
import '../../services/training/plan_builder.dart';
import '../../services/training/week_templates.dart';

/// The days someone wants to train and what each one is for.
class WeekDraft {
  const WeekDraft(this.weekdays, this.groups, {this.template});

  /// The split PAL suggests for a number of days.
  factory WeekDraft.suggested(List<int> weekdays) =>
      WeekDraft.template(weekdays, 0);

  factory WeekDraft.template(List<int> weekdays, int index) => WeekDraft(
        weekdays,
        templatesFor(weekdays.length)[index].days,
        template: index,
      );

  /// The week of a plan, to change from there.
  factory WeekDraft.of(Plan plan) {
    final weekdays = [for (final day in plan.days) day.weekday];
    final groups = [for (final day in plan.days) day.groups];
    final templates = templatesFor(weekdays.length);
    final match = templates.indexWhere((template) =>
        template.days.length == groups.length &&
        [
          for (var i = 0; i < groups.length; i++)
            _same(template.days[i], groups[i]),
        ].every((same) => same));
    return WeekDraft(weekdays, groups, template: match < 0 ? null : match);
  }

  /// In weekday order.
  final List<int> weekdays;

  /// One list for each weekday.
  final List<List<MuscleGroup>> groups;

  /// The template this is, or null for someone's own split.
  final int? template;

  static bool _same(List<MuscleGroup> a, List<MuscleGroup> b) =>
      a.length == b.length && a.toSet().containsAll(b);

  bool get complete => groups.every((day) => day.isNotEmpty);

  List<DayFocus> get week => [
        for (var i = 0; i < weekdays.length; i++)
          DayFocus(weekdays[i], groups[i]),
      ];

  /// The same split on other days. An own split keeps what each day was for.
  WeekDraft on(List<int> next) {
    final sorted = [...next]..sort();
    if (template != null) return WeekDraft.suggested(sorted);
    return WeekDraft(sorted, [
      for (final weekday in sorted)
        weekdays.contains(weekday)
            ? groups[weekdays.indexOf(weekday)]
            : const <MuscleGroup>[],
    ]);
  }

  WeekDraft toggle(int day, MuscleGroup group) => WeekDraft(weekdays, [
        for (final (i, current) in groups.indexed)
          if (i != day)
            current
          else if (current.contains(group))
            [...current]..remove(group)
          else
            [...current, group],
      ]);

  /// The days moved to the order from [betterOrder].
  WeekDraft reorder(List<int> order) =>
      WeekDraft(weekdays, [for (final i in order) groups[i]]);

  WeekDraft asOwn() => WeekDraft(weekdays, groups);
}
