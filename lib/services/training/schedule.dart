import '../../core/utils/format.dart';
import '../../models/plan.dart';

/// The workout to do next and how many days away it is (0 is today).
class NextUp {
  const NextUp(this.day, this.inDays);

  final PlanDay day;
  final int inDays;
}

/// Finds the next workout in the plan's order.
///
/// The order wins over the calendar: someone who misses Tuesday does Tuesday's
/// workout on Thursday, so no muscle gets skipped. After more than a week
/// away the plan starts again from the current weekday.
NextUp? nextUp(
  Plan plan, {
  required DateTime now,
  String? lastDayId,
  DateTime? lastAt,
}) {
  final days = plan.days;
  if (days.isEmpty) return null;
  final trainedToday = lastAt != null && daysBetween(lastAt, now) == 0;

  // The first training weekday from today on, or from tomorrow.
  var wait = trainedToday ? 1 : 0;
  while (!plan.trainsOn(_weekday(now, wait))) {
    wait++;
  }

  final last = days.indexWhere((day) => day.id == lastDayId);
  final recent = lastAt != null && daysBetween(lastAt, now) <= 7;
  final day = last >= 0 && recent
      ? days[(last + 1) % days.length]
      : days.firstWhere((day) => day.weekday == _weekday(now, wait));
  return NextUp(day, wait);
}

int _weekday(DateTime now, int inDays) => (now.weekday - 1 + inDays) % 7 + 1;

/// Monday 0:00 of the week that [date] falls in.
DateTime weekStart(DateTime date) =>
    DateTime(date.year, date.month, date.day - (date.weekday - 1));
