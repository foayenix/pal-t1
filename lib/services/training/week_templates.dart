import '../../models/muscle.dart';
import '../../models/plan.dart';
import 'plan_builder.dart';

const _upper = [
  MuscleGroup.chest,
  MuscleGroup.back,
  MuscleGroup.shoulders,
  MuscleGroup.arms,
];
const _lower = [MuscleGroup.legs, MuscleGroup.glutes, MuscleGroup.core];
const _push = [MuscleGroup.chest, MuscleGroup.shoulders, MuscleGroup.arms];
const _pull = [MuscleGroup.back, MuscleGroup.arms];
const _full = MuscleGroup.values;

/// A ready-made way to divide the week.
class WeekTemplate {
  const WeekTemplate(this.name, this.detail, this.days);

  final String name;
  final String detail;
  final List<List<MuscleGroup>> days;

  List<DayFocus> on(List<int> weekdays) => [
        for (var i = 0; i < days.length; i++) DayFocus(weekdays[i], days[i]),
      ];
}

/// Templates for a number of training days. The first one is the suggestion:
/// the split that trains every muscle at least twice a week where that fits.
List<WeekTemplate> templatesFor(int days) => switch (days) {
      1 => const [
          WeekTemplate('Full body', 'Everything in one session', [_full]),
        ],
      2 => const [
          WeekTemplate('Full body', 'Everything, twice a week', [_full, _full]),
          WeekTemplate('Upper and lower', 'One day each', [_upper, _lower]),
        ],
      3 => const [
          WeekTemplate(
              'Full body', 'Everything, three times', [_full, _full, _full]),
          WeekTemplate('Push, pull, legs', 'Each area once a week',
              [_push, _pull, _lower]),
        ],
      4 => const [
          WeekTemplate('Upper and lower', 'Everything, twice a week',
              [_upper, _lower, _upper, _lower]),
          WeekTemplate('Arms get two days', 'Shoulders, back, legs, chest', [
            [MuscleGroup.arms, MuscleGroup.shoulders],
            [MuscleGroup.back, MuscleGroup.arms],
            _lower,
            [MuscleGroup.chest, MuscleGroup.shoulders],
          ]),
        ],
      5 => const [
          WeekTemplate('Upper, lower, push, pull, legs',
              'Everything, twice a week', [_upper, _lower, _push, _pull, _lower]),
          WeekTemplate('One area a day', 'Each area once a week', [
            [MuscleGroup.chest],
            [MuscleGroup.back],
            _lower,
            [MuscleGroup.shoulders, MuscleGroup.core],
            [MuscleGroup.arms],
          ]),
        ],
      _ => const [
          WeekTemplate('Push, pull, legs', 'Everything, twice a week',
              [_push, _pull, _lower, _push, _pull, _lower]),
        ],
    };

/// Weekdays that spread [days] sessions with rest in between where possible.
List<int> defaultWeekdays(int days) => switch (days) {
      1 => const [DateTime.monday],
      2 => const [DateTime.monday, DateTime.thursday],
      3 => const [DateTime.monday, DateTime.wednesday, DateTime.friday],
      4 => const [
          DateTime.monday,
          DateTime.tuesday,
          DateTime.thursday,
          DateTime.friday,
        ],
      5 => const [
          DateTime.monday,
          DateTime.tuesday,
          DateTime.wednesday,
          DateTime.thursday,
          DateTime.friday,
        ],
      _ => const [
          DateTime.monday,
          DateTime.tuesday,
          DateTime.wednesday,
          DateTime.thursday,
          DateTime.friday,
          DateTime.saturday,
        ],
    };

/// How much two days that touch each other compete for the same muscles.
double _clash(Set<MuscleGroup> a, Set<MuscleGroup> b) {
  // Areas that work together even when they have different names.
  const linked = {
    (MuscleGroup.chest, MuscleGroup.shoulders): .5,
    (MuscleGroup.chest, MuscleGroup.arms): .3,
    (MuscleGroup.shoulders, MuscleGroup.arms): .3,
    (MuscleGroup.back, MuscleGroup.arms): .3,
    (MuscleGroup.legs, MuscleGroup.glutes): .7,
  };
  var score = 0.0;
  for (final x in a) {
    for (final y in b) {
      if (x == y) {
        score += x == MuscleGroup.core ? .2 : 1;
      } else {
        score += linked[(x, y)] ?? linked[(y, x)] ?? 0;
      }
    }
  }
  return score;
}

double _weekClash(List<int> weekdays, List<Set<MuscleGroup>> groups) {
  var score = 0.0;
  for (var i = 0; i < weekdays.length; i++) {
    for (var j = 0; j < weekdays.length; j++) {
      if (i != j && isNextDay(weekdays[i], weekdays[j])) {
        score += _clash(groups[i], groups[j]);
      }
    }
  }
  return score;
}

/// The same training days in an order that gives muscles more rest, or null
/// when the current order is already as good as it gets.
///
/// Returns the index of the day that should move to each weekday.
List<int>? betterOrder(List<int> weekdays, List<List<MuscleGroup>> groups) {
  final sets = [for (final day in groups) day.toSet()];
  final current = _weekClash(weekdays, sets);
  var best = current;
  List<int>? bestOrder;
  void visit(List<int> chosen, Set<int> free) {
    if (free.isEmpty) {
      final score = _weekClash(weekdays, [for (final i in chosen) sets[i]]);
      if (score < best - .01) {
        best = score;
        bestOrder = List.of(chosen);
      }
      return;
    }
    for (final i in free) {
      visit([...chosen, i], {...free}..remove(i));
    }
  }

  visit([], {for (var i = 0; i < groups.length; i++) i});
  // Moving days around is only worth asking for when it clearly helps.
  return current - best >= .5 ? bestOrder : null;
}

/// [plan] with its days moved to the order from [betterOrder].
Plan reordered(Plan plan, List<int> order) => plan.withDays([
      for (var i = 0; i < order.length; i++)
        plan.days[order[i]].copyWith(
          weekday: plan.days[i].weekday,
          // The note explains the old neighbours.
          focus: () => null,
        ),
    ]);
