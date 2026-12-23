import '../../models/exercise.dart';
import '../../models/profile.dart';

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', //
  'August', 'September', 'October', 'November', 'December',
];

const _weekdays = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', //
  'Friday', 'Saturday', 'Sunday',
];

String weekdayName(int weekday) => _weekdays[weekday - 1];

String weekdayShort(int weekday) => _weekdays[weekday - 1].substring(0, 3);

String monthName(int month) => _months[month - 1];

String monthShort(int month) => _months[month - 1].substring(0, 3);

/// "4 Mar", with the year when it is not [now]'s.
String shortDate(DateTime date, {DateTime? now}) {
  final base = '${date.day} ${monthShort(date.month)}';
  return now != null && now.year == date.year ? base : '$base ${date.year}';
}

/// The day [date] falls on, without the time.
DateTime dayOf(DateTime date) => DateTime(date.year, date.month, date.day);

/// Whole calendar days from [from] to [to], whatever the clock times are.
int daysBetween(DateTime from, DateTime to) =>
    DateTime.utc(to.year, to.month, to.day)
        .difference(DateTime.utc(from.year, from.month, from.day))
        .inDays;

/// "Today", "Yesterday", "3 days ago" or a date.
String relativeDay(DateTime date, DateTime now) {
  final days = daysBetween(date, now);
  if (days <= 0) return 'Today';
  if (days == 1) return 'Yesterday';
  if (days < 7) return '$days days ago';
  return shortDate(date, now: now);
}

/// "5 weeks" or "3 months", for how long something took.
String span(int days) {
  if (days < 14) return plural(days, 'day');
  if (days < 70) return plural((days / 7).round(), 'week');
  if (days < 700) return plural((days / 30.44).round(), 'month');
  return plural((days / 365.25).round(), 'year');
}

String plural(int count, String word, [String? many]) =>
    '$count ${count == 1 ? word : many ?? '${word}s'}';

/// 62.5 becomes "62.5" and 60.0 becomes "60".
String number(double value, {int digits = 1}) {
  final text = value.toStringAsFixed(digits);
  if (!text.contains('.')) return text;
  return text.replaceFirst(RegExp(r'\.?0+$'), '');
}

/// 12500 becomes "12,500".
String thousands(num value) => value.round().toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+$)'),
      (_) => ',',
    );

/// A weight in the person's own unit, without the unit.
String weightNumber(double kg, WeightUnit unit) =>
    number(unit.fromKg(kg), digits: 2);

String weight(double kg, WeightUnit unit) =>
    '${weightNumber(kg, unit)} ${unit.label}';

/// Keeps every weight in [text] on one line, never "50" here and "kg" there.
String unbroken(String text) => text.replaceAllMapped(
    RegExp(r'(\d) (kg|lb)\b'), (match) => '${match[1]}\u00A0${match[2]}');

/// "6 to 10", or "10" when both ends are the same.
String range(int min, int max) => min == max ? '$min' : '$min to $max';

String measureWord(Measure measure, [int count = 2]) => switch (measure) {
      Measure.reps => count == 1 ? 'rep' : 'reps',
      Measure.seconds => count == 1 ? 'second' : 'seconds',
      Measure.minutes => count == 1 ? 'minute' : 'minutes',
    };

/// "1:30" for a countdown.
String clock(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

/// "52 min" or "1 h 5 min".
String duration(Duration value) {
  final minutes = value.inMinutes;
  if (minutes < 60) return '$minutes min';
  final rest = minutes % 60;
  return rest == 0 ? '${minutes ~/ 60} h' : '${minutes ~/ 60} h $rest min';
}

/// "chest", "chest and back" or "chest, back and arms".
String joinWords(Iterable<String> words) {
  final list = words.toList();
  if (list.length < 2) return list.join();
  return '${list.sublist(0, list.length - 1).join(', ')} and ${list.last}';
}
