import '../../core/utils/format.dart';
import '../../models/plan.dart';
import '../../models/workout.dart';
import '../training/schedule.dart';

/// Something the phone says at a set time.
class Reminder {
  const Reminder({required this.at, required this.title, required this.text});

  final DateTime at;
  final String title;
  final String text;
}

/// PAL goes quiet after this many without an answer. Someone who ignored five
/// does not need a sixth, and would turn all of them off.
const maxReminders = 5;

/// The next reminders if nothing gets logged from [now] on.
///
/// A phone shows them without asking PAL, so they are written ahead for the
/// case that the person stays away. Every workout and every start of the app
/// writes them again.
///
/// [minutes] is the time of day. [lastDayId] and [lastDayAt] are the last
/// workout from the plan, as in [nextUp]. [trainedAt] is the last of any kind.
List<Reminder> upcomingReminders(
  Plan plan, {
  required DateTime now,
  required int minutes,
  String? lastDayId,
  DateTime? lastDayAt,
  DateTime? trainedAt,
}) {
  if (plan.days.isEmpty) return const [];
  final today = dayOf(now);
  DateTime later(DateTime day, int days) =>
      DateTime(day.year, day.month, day.day + days);
  PlanDay dayOn(DateTime date) =>
      nextUp(plan, now: date, lastDayId: lastDayId, lastAt: lastDayAt)!.day;

  // Nobody misses a day that is not over, or one from before the plan.
  var from = later(plan.createdAt, 1);
  if (trainedAt != null && !trainedAt.isBefore(from)) {
    from = later(trainedAt, 1);
  }

  final reminders = <Reminder>[];
  for (var i = 0; reminders.length < maxReminders && i < 7 * 6; i++) {
    final date = later(today, i);
    final at = DateTime(date.year, date.month, date.day, 0, minutes);
    if (!at.isAfter(now)) continue;
    if (trainedAt != null && daysBetween(trainedAt, date) == 0) continue;

    final missed = _planned(plan, from, date);
    final day = dayOn(date);
    final yesterday = later(date, -1);
    final String title;
    final String text;
    if (plan.trainsOn(date.weekday)) {
      if (reminders.length == maxReminders - 1) {
        title = 'Last reminder for now';
        text =
            'PAL stays quiet until you open it. ${day.name} is ready when '
            'you are.';
      } else if (missed < 2) {
        title = '${day.name} today';
        text = missed == 0
            ? '${plural(day.items.length, 'exercise')} in your plan.'
            : 'You missed the last one. Nothing to make up, just do this one.';
      } else {
        title = trainedAt == null
            ? 'Your first workout is waiting'
            : '${span(daysBetween(trainedAt, date))} without a workout';
        text = day.items.length > 2
            ? 'Do only the first two exercises of ${day.name}. That beats '
                  'another day off.'
            : 'Do ${day.name} today. That beats another day off.';
      }
    } else if (missed == 1 &&
        reminders.length < maxReminders - 1 &&
        plan.trainsOn(yesterday.weekday) &&
        // Tomorrow has a reminder of its own.
        !plan.trainsOn(later(date, 1).weekday) &&
        // PAL has to offer the same workout today.
        dayOn(yesterday).id == day.id) {
      title = 'You missed yesterday';
      text = '${day.name} works today too.';
    } else {
      continue;
    }
    reminders.add(Reminder(at: at, title: title, text: text));
  }
  return reminders;
}

/// How many training days there are from [from] until the day before [to].
int _planned(Plan plan, DateTime from, DateTime to) {
  var count = 0;
  for (
    var day = dayOf(from);
    day.isBefore(to);
    day = DateTime(day.year, day.month, day.day + 1)
  ) {
    if (plan.trainsOn(day.weekday)) count++;
  }
  return count;
}

/// An hour before the person usually trains, or five in the afternoon as long
/// as PAL does not know. In minutes after midnight.
int usualReminderTime(List<Workout> workouts) {
  final starts = [
    for (final workout in workouts)
      // Another app may not have kept the time.
      if (workout.duration > Duration.zero)
        workout.startedAt.hour * 60 + workout.startedAt.minute,
  ].take(10).toList()..sort();
  if (starts.length < 3) return 17 * 60;
  final before = starts[starts.length ~/ 2] - 60;
  return (before ~/ 15 * 15).clamp(6 * 60, 21 * 60);
}
