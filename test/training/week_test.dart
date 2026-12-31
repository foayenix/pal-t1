import 'package:flutter_test/flutter_test.dart';
import 'package:pal_app/models/muscle.dart';
import 'package:pal_app/models/plan.dart';
import 'package:pal_app/services/training/plan_builder.dart';
import 'package:pal_app/services/training/volume.dart';
import 'package:pal_app/services/training/week_templates.dart';

import '../helpers.dart';

void main() {
  test('Sunday is next to Monday', () {
    expect(isNextDay(DateTime.sunday, DateTime.monday), isTrue);
    expect(isNextDay(DateTime.monday, DateTime.tuesday), isTrue);
    expect(isNextDay(DateTime.tuesday, DateTime.monday), isFalse);
    expect(isNextDay(DateTime.friday, DateTime.monday), isFalse);
  });

  test('every template fits its number of days', () {
    for (var days = 1; days <= 6; days++) {
      expect(defaultWeekdays(days).length, days);
      for (final template in templatesFor(days)) {
        expect(template.days.length, days, reason: template.name);
      }
    }
  });

  test('suggests moving a leg day between two back days', () {
    final order = betterOrder(
      const [DateTime.monday, DateTime.tuesday, DateTime.friday],
      const [
        [MuscleGroup.back],
        [MuscleGroup.back, MuscleGroup.arms],
        [MuscleGroup.legs],
      ],
    );
    expect(order, isNotNull);
    // Friday touches neither, so one back day has to move there.
    expect(order!.last, isNot(2));
  });

  test('leaves a good order alone', () {
    expect(
      betterOrder(
        const [
          DateTime.monday,
          DateTime.tuesday,
          DateTime.thursday,
          DateTime.friday,
        ],
        const [
          [MuscleGroup.chest, MuscleGroup.back],
          [MuscleGroup.legs, MuscleGroup.glutes],
          [MuscleGroup.chest, MuscleGroup.back],
          [MuscleGroup.legs, MuscleGroup.glutes],
        ],
      ),
      isNull,
    );
  });

  test('finds muscles that work hard two days in a row', () {
    PlanDay day(String id, int weekday, String exercise) => PlanDay(
      id: id,
      weekday: weekday,
      groups: const [MuscleGroup.chest],
      items: [
        PlanItem(
          exerciseId: exercise,
          sets: 4,
          repMin: 6,
          repMax: 10,
          rest: 120,
        ),
      ],
    );
    Plan plan(int second) => Plan(
      createdAt: DateTime(2026),
      days: [
        day('a', DateTime.monday, 'barbell_bench_press'),
        day('b', second, 'incline_dumbbell_press'),
      ],
    );
    final overlaps = findOverlaps(plan(DateTime.tuesday), library);
    expect(overlaps.single.muscles, [Muscle.chest]);
    expect(overlaps.single.text, contains('Monday and Tuesday'));
    expect(findOverlaps(plan(DateTime.thursday), library), isEmpty);
  });

  test('moving days keeps the exercises and the weekdays', () {
    final plan = PlanBuilder(
      library: library,
      profile: gymProfile,
    ).build(templatesFor(3).last.on(defaultWeekdays(3)), now: DateTime(2026));
    final moved = reordered(plan, const [1, 2, 0]);
    expect(moved.days.map((d) => d.weekday), plan.days.map((d) => d.weekday));
    expect(moved.days.first.items, same(plan.days[1].items));
  });
}
