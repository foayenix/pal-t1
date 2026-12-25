import 'package:flutter_test/flutter_test.dart';
import 'package:pal_app/models/plan.dart';
import 'package:pal_app/models/profile.dart';
import 'package:pal_app/services/training/plates.dart';
import 'package:pal_app/services/training/schedule.dart';

PlanDay _day(String id, int weekday) =>
    PlanDay(id: id, weekday: weekday, groups: const [], items: const []);

final _plan = Plan(
  createdAt: DateTime(2026),
  days: [
    _day('mon', DateTime.monday),
    _day('tue', DateTime.tuesday),
    _day('thu', DateTime.thursday),
    _day('fri', DateTime.friday),
  ],
);

void main() {
  // 2 March 2026 is a Monday.
  final monday = DateTime(2026, 3, 2, 9);
  DateTime day(int days) => DateTime(2026, 3, 2 + days, 18);

  (String, int) next(DateTime now, {String? last, DateTime? at}) {
    final result = nextUp(_plan, now: now, lastDayId: last, lastAt: at)!;
    return (result.day.id, result.inDays);
  }

  group('the next workout', () {
    test('starts with the first training day from today', () {
      expect(next(monday), ('mon', 0));
      expect(next(day(2)), ('thu', 1));
      expect(next(day(5)), ('mon', 2));
    });

    test('follows the plan', () {
      expect(next(day(1), last: 'mon', at: monday), ('tue', 0));
      expect(next(day(2), last: 'tue', at: day(1)), ('thu', 1));
      expect(next(day(7), last: 'fri', at: day(4)), ('mon', 0));
    });

    test('is for the next training day once today is done', () {
      expect(next(day(0), last: 'mon', at: monday), ('tue', 1));
      expect(next(day(4), last: 'fri', at: DateTime(2026, 3, 6, 7)), (
        'mon',
        3,
      ));
    });

    test('a missed day is not skipped', () {
      expect(next(day(3), last: 'mon', at: monday), ('tue', 0));
    });

    test('after more than a week away it follows the calendar again', () {
      expect(next(day(10), last: 'mon', at: monday), ('thu', 0));
    });

    test('a workout from an old plan does not matter', () {
      expect(next(day(1), last: 'gone', at: monday), ('tue', 0));
    });

    test('there is none without training days', () {
      expect(
        nextUp(
          Plan(createdAt: DateTime(2026), days: const []),
          now: monday,
        ),
        isNull,
      );
    });
  });

  test('weeks start on Monday', () {
    expect(weekStart(day(6)), DateTime(2026, 3, 2));
    expect(weekStart(monday), DateTime(2026, 3, 2));
    expect(weekStart(DateTime(2026, 3, 1, 23)), DateTime(2026, 2, 23));
  });

  group('plates', () {
    test('per side, heaviest first', () {
      expect(platesFor(100, WeightUnit.kg)!.perSide, [25, 15]);
      expect(platesFor(62.5, WeightUnit.kg)!.perSide, [20, 1.25]);
      expect(platesFor(225, WeightUnit.lb)!.perSide, [45, 45]);
      expect(platesFor(20, WeightUnit.kg)!.perSide, isEmpty);
    });

    test('a weight below the bar has no plates', () {
      expect(platesFor(15, WeightUnit.kg), isNull);
    });

    test('says what is missing', () {
      final load = platesFor(61, WeightUnit.kg)!;
      expect(load.perSide, [20]);
      expect(load.short, closeTo(1, .001));
    });
  });
}
