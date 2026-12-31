import 'package:flutter_test/flutter_test.dart';
import 'package:pal_app/models/muscle.dart';
import 'package:pal_app/models/plan.dart';
import 'package:pal_app/models/workout.dart';
import 'package:pal_app/services/reminders/reminder_plan.dart';

/// Four days a week.
final _plan = _week({
  DateTime.monday: MuscleGroup.arms,
  DateTime.tuesday: MuscleGroup.back,
  DateTime.thursday: MuscleGroup.legs,
  DateTime.friday: MuscleGroup.chest,
});

Plan _week(Map<int, MuscleGroup> days, {DateTime? from, int exercises = 3}) =>
    Plan(
      createdAt: from ?? DateTime(2026),
      days: [
        for (final MapEntry(key: weekday, value: group) in days.entries)
          PlanDay(
            id: group.name,
            weekday: weekday,
            groups: [group],
            items: [
              for (var i = 0; i < exercises; i++)
                const PlanItem(
                  exerciseId: 'plank',
                  sets: 3,
                  repMin: 6,
                  repMax: 10,
                  rest: 90,
                ),
            ],
          ),
      ],
    );

/// 2 March 2026 is a Monday.
DateTime _march(int day, [int hour = 9]) => DateTime(2026, 3, day, hour);

/// The day of the month, the title and the text of every reminder at 17:00.
List<(int, String, String)> _set(
  DateTime now, {
  Plan? plan,
  String? last,
  DateTime? lastAt,
  DateTime? trainedAt,
}) {
  final reminders = upcomingReminders(
    plan ?? _plan,
    now: now,
    minutes: 17 * 60,
    lastDayId: last,
    lastDayAt: lastAt,
    trainedAt: trainedAt ?? lastAt,
  );
  for (final reminder in reminders) {
    expect((reminder.at.hour, reminder.at.minute), (17, 0));
    expect(reminder.at.isAfter(now), isTrue);
  }
  return [for (final r in reminders) (r.at.day, r.title, r.text)];
}

void main() {
  const planned = '3 exercises in your plan.';
  const missedOne =
      'You missed the last one. Nothing to make up, just do this one.';
  String two(String day) =>
      'Do only the first two exercises of $day. That beats another day off.';
  String last(String day) =>
      'PAL stays quiet until you open it. $day is ready when you are.';

  test('someone trains on Monday and then stays away', () {
    expect(_set(_march(2, 18), last: 'arms', lastAt: _march(2)), [
      (3, 'Back today', planned),
      // Nothing on Wednesday, because Thursday has a reminder of its own.
      (5, 'Back today', missedOne),
      (6, '4 days without a workout', two('Back')),
      (9, '7 days without a workout', two('Back')),
      (10, 'Last reminder for now', last('Back')),
    ]);
  });

  test('one more on the day after a missed one, when the next is far', () {
    final plan = _week({
      DateTime.monday: MuscleGroup.arms,
      DateTime.thursday: MuscleGroup.back,
    });
    expect(
      _set(_march(2, 18), plan: plan, last: 'arms', lastAt: _march(2)).take(3),
      [
        (5, 'Back today', planned),
        (6, 'You missed yesterday', 'Back works today too.'),
        (9, 'Back today', missedOne),
      ],
    );
  });

  test('that one more has to be the workout PAL shows on that day', () {
    // On the 8th day after the last workout the calendar leads again, and
    // Tuesday would show Thursday's workout.
    final plan = _week({
      DateTime.monday: MuscleGroup.arms,
      DateTime.thursday: MuscleGroup.back,
    });
    expect(
      _set(
        _march(2, 18),
        plan: plan,
        last: 'back',
        lastAt: _march(2),
      ).map((r) => r.$1),
      [5, 6, 9, 12, 16],
    );
  });

  test('today counts until its time, and not once it is trained', () {
    expect(_set(_march(2, 16)).first.$1, 2);
    expect(_set(_march(2, 17)).first.$1, 3);
    expect(_set(_march(2, 16), trainedAt: _march(2)).first, (
      3,
      'Back today',
      planned,
    ));
  });

  test('any workout ends the count of missed days', () {
    // Monday's workout, then an open one on Friday instead of the plan.
    expect(
      _set(
        _march(6, 18),
        last: 'arms',
        lastAt: _march(2),
        trainedAt: _march(6),
      ).first,
      (9, 'Back today', planned),
    );
  });

  test('nobody missed a day before the plan existed', () {
    final plan = _week({
      DateTime.monday: MuscleGroup.arms,
      DateTime.tuesday: MuscleGroup.back,
    }, from: _march(3, 18));
    expect(_set(_march(3, 18), plan: plan), [
      (9, 'Arms today', planned),
      (10, 'Back today', missedOne),
      (16, 'Your first workout is waiting', two('Arms')),
      (17, 'Your first workout is waiting', two('Back')),
      (23, 'Last reminder for now', last('Arms')),
    ]);
  });

  test('a short day is not cut to two exercises', () {
    final plan = _week({
      DateTime.monday: MuscleGroup.arms,
      DateTime.tuesday: MuscleGroup.back,
      DateTime.wednesday: MuscleGroup.legs,
    }, exercises: 2);
    expect(_set(_march(3, 18), plan: plan, trainedAt: _march(1)).first, (
      4,
      '3 days without a workout',
      'Do Legs today. That beats another day off.',
    ));
  });

  test('a day keeps its hour when the clocks change', () {
    // Runs in the time zone of the computer. The last Sunday of March is when
    // Europe changes.
    for (final (day, _, _) in _set(_march(27, 18))) {
      expect(day, isIn([30, 31, 2, 3, 6]));
    }
  });

  group('the usual time', () {
    Workout workout(int hour, int minute, {int minutes = 60}) {
      final start = DateTime(2026, 3, 2, hour, minute);
      return Workout(
        id: 0,
        name: 'Test',
        startedAt: start,
        finishedAt: start.add(Duration(minutes: minutes)),
        exercises: const [],
      );
    }

    test('is an hour before most workouts, on a quarter of an hour', () {
      expect(
        usualReminderTime([workout(18, 40), workout(7, 0), workout(18, 20)]),
        17 * 60 + 15,
      );
    });

    test('is five while PAL does not know', () {
      expect(usualReminderTime(const []), 17 * 60);
      expect(usualReminderTime([workout(7, 0), workout(7, 0)]), 17 * 60);
      // Another app gave no time of day.
      expect(
        usualReminderTime([
          for (var i = 0; i < 5; i++) workout(0, 0, minutes: 0),
        ]),
        17 * 60,
      );
    });

    test('wakes nobody up', () {
      expect(usualReminderTime(List.filled(3, workout(5, 30))), 6 * 60);
      expect(usualReminderTime(List.filled(3, workout(23, 45))), 21 * 60);
    });
  });
}
