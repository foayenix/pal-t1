import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import '../../models/profile.dart';
import 'csv.dart';

enum GymApp {
  strong('Strong'),
  hevy('Hevy'),
  fitNotes('FitNotes'),
  other('Another app');

  const GymApp(this.label);

  final String label;
}

/// Thrown when a file holds no workouts that PAL can read. The text is for the
/// person.
class UnreadableLog implements Exception {
  const UnreadableLog(this.message);

  final String message;
}

/// One set as the other app wrote it down.
class OldSet {
  const OldSet({
    required this.weight,
    required this.unit,
    required this.reps,
    required this.seconds,
    required this.warmup,
  });

  final double? weight;

  /// Null when the file does not say.
  final WeightUnit? unit;
  final int? reps;
  final double? seconds;
  final bool warmup;
}

class OldExercise {
  const OldExercise(this.name, this.sets);

  /// What the other app calls it.
  final String name;
  final List<OldSet> sets;
}

class OldWorkout {
  const OldWorkout({
    required this.name,
    required this.startedAt,
    required this.finishedAt,
    required this.exercises,
  });

  final String name;
  final DateTime startedAt;

  /// The same as [startedAt] when the file does not say how long it took.
  final DateTime finishedAt;
  final List<OldExercise> exercises;
}

/// Everything in a file from another app.
class OldLog {
  const OldLog({
    required this.app,
    required this.workouts,
    required this.unreadable,
  });

  final GymApp app;

  /// Oldest first.
  final List<OldWorkout> workouts;

  /// Rows without a date that PAL understands.
  final int unreadable;

  /// Whether the person has to say if the weights are kilograms or pounds.
  bool get needsUnit => workouts.any(
    (workout) => workout.exercises.any(
      (exercise) => exercise.sets.any(
        (set) => set.unit == null && (set.weight ?? 0) != 0,
      ),
    ),
  );

  /// How many sets there are of each exercise, the most first.
  Map<String, int> get exercises {
    final counts = <String, int>{};
    for (final workout in workouts) {
      for (final exercise in workout.exercises) {
        counts.update(
          exercise.name,
          (count) => count + exercise.sets.length,
          ifAbsent: () => exercise.sets.length,
        );
      }
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Map.fromEntries(sorted);
  }
}

/// Reads a file that another app exported.
///
/// The columns of Strong, Hevy and FitNotes changed over the years, so they are
/// found by name and none but the date and the exercise has to be there.
OldLog readWorkoutFile(Uint8List bytes) {
  final text = utf8.decode(bytes, allowMalformed: true);
  final rows = readCsv(text.startsWith('\uFEFF') ? text.substring(1) : text);
  final columns = _Columns(rows.isEmpty ? const [] : rows.first);
  if (columns.date < 0 || columns.exercise < 0) {
    throw const UnreadableLog(
      'PAL found no workouts in this file. It needs the CSV file that Strong, '
      'Hevy or FitNotes makes when you export your workouts. Set that app to '
      'English first.',
    );
  }

  final workouts = <String, _Open>{};
  var unreadable = 0;
  for (final row in rows.skip(1)) {
    String at(int column) =>
        column < 0 || column >= row.length ? '' : row[column];
    final name = at(columns.exercise);
    final kind = at(columns.kind).toLowerCase();
    // Strong puts notes and rests between the sets.
    if (name.isEmpty || kind.startsWith('rest') || kind.startsWith('note')) {
      continue;
    }
    final date = readDate(at(columns.date));
    if (date == null) {
      unreadable++;
      continue;
    }
    final title = at(columns.title);
    final open = workouts.putIfAbsent('$date|$title', () {
      final end = readDate(at(columns.end));
      final length = readDuration(at(columns.length));
      final finished = end ?? date.add(length ?? Duration.zero);
      return _Open(
        title.isEmpty ? 'Workout' : title,
        date,
        // Someone who forgot to stop the clock did not train for two days.
        finished.isBefore(date) || finished.difference(date).inHours > 12
            ? date
            : finished,
      );
    });
    final (weight, unit) = columns.weightOf(at);
    open.exercises
        .putIfAbsent(name, () => [])
        .add(
          OldSet(
            weight: weight,
            unit: unit,
            reps: readNumber(at(columns.reps))?.round(),
            seconds: readSeconds(at(columns.seconds)),
            warmup: kind == 'w' || kind.startsWith('warm'),
          ),
        );
  }
  if (workouts.isEmpty) {
    throw UnreadableLog(
      unreadable == 0
          ? 'There are no workouts in this file.'
          : 'PAL cannot read the dates in this file. Set the other app to '
                'English and export again.',
    );
  }
  return OldLog(
    app: columns.app,
    unreadable: unreadable,
    workouts: [
      for (final open in workouts.values)
        OldWorkout(
          name: open.name,
          startedAt: open.startedAt,
          finishedAt: open.finishedAt,
          exercises: [
            for (final entry in open.exercises.entries)
              OldExercise(entry.key, entry.value),
          ],
        ),
    ]..sort((a, b) => a.startedAt.compareTo(b.startedAt)),
  );
}

class _Open {
  _Open(this.name, this.startedAt, this.finishedAt);

  final String name;
  final DateTime startedAt;
  final DateTime finishedAt;
  final exercises = <String, List<OldSet>>{};
}

/// Where everything is in the file.
class _Columns {
  _Columns(List<String> header)
    : _names = [
        for (final name in header)
          name.toLowerCase().replaceAll(RegExp('[^a-z#]+'), ' ').trim(),
      ];

  final List<String> _names;

  int _find(List<String> names) {
    for (final name in names) {
      final i = _names.indexOf(name);
      if (i >= 0) return i;
    }
    return -1;
  }

  late final date = _find(const ['date', 'start time', 'workout date']);
  late final end = _find(const ['end time']);
  late final length = _find(const ['duration', 'duration sec', 'duration s']);
  late final title = _find(const ['workout name', 'title', 'workout']);
  late final exercise = _find(const [
    'exercise name',
    'exercise title',
    'exercise',
  ]);
  late final kind = _find(const ['set order', 'set type', 'kind']);
  late final reps = _find(const ['reps', 'repetitions']);
  late final seconds = _find(const ['seconds', 'duration seconds', 'time']);
  late final _kg = _find(const ['weight kg', 'weight kgs']);
  late final _lb = _find(const ['weight lbs', 'weight lb']);
  late final _weight = _find(const ['weight']);
  late final _unit = _find(const ['weight unit', 'unit']);

  GymApp get app {
    if (_names.contains('exercise title')) return GymApp.hevy;
    if (_names.contains('set order')) return GymApp.strong;
    if (_names.contains('category')) return GymApp.fitNotes;
    return GymApp.other;
  }

  (double?, WeightUnit?) weightOf(String Function(int column) at) {
    if (readNumber(at(_kg)) case final kg?) return (kg, WeightUnit.kg);
    if (readNumber(at(_lb)) case final lb?) return (lb, WeightUnit.lb);
    final unit = at(_unit).toLowerCase();
    return (
      readNumber(at(_weight)),
      unit.startsWith('kg')
          ? WeightUnit.kg
          : unit.startsWith('lb')
          ? WeightUnit.lb
          : null,
    );
  }
}

/// 82.5, also when it is written as "82,5". Null for anything else.
double? readNumber(String text) {
  final value = double.tryParse(text.replaceAll(',', '.'));
  return value == null || !value.isFinite ? null : value;
}

/// Seconds, also when they are written as "0:01:30".
double? readSeconds(String text) {
  if (!text.contains(':')) return readNumber(text);
  var total = 0.0;
  for (final part in text.split(':')) {
    final value = readNumber(part);
    if (value == null) return null;
    total = total * 60 + value;
  }
  return total;
}

/// "1h 5m", "44m" or a number of seconds.
Duration? readDuration(String text) {
  if (readSeconds(text) case final seconds?) {
    return Duration(seconds: seconds.round());
  }
  final parts = RegExp(r'(\d+)\s*([hms])').allMatches(text.toLowerCase());
  if (parts.isEmpty) return null;
  return parts.fold<Duration>(Duration.zero, (total, part) {
    final value = min(int.parse(part[1]!), 100000);
    return total +
        switch (part[2]) {
          'h' => Duration(hours: value),
          'm' => Duration(minutes: value),
          _ => Duration(seconds: value),
        };
  });
}

const _months = [
  'jan', 'feb', 'mar', 'apr', 'may', 'jun', //
  'jul', 'aug', 'sep', 'oct', 'nov', 'dec',
];

/// Reads "2025-12-22 08:00:00", "22 Dec 2025, 08:00" and "Dec 22, 2025, 8:00
/// AM". A date such as 03/04/2025 stays unread: it is another day in another
/// country.
DateTime? readDate(String text) {
  final iso = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})').firstMatch(text);
  final named = RegExp(r'^(\d{1,2})\s+([A-Za-z]{3})[a-z]*\.?,?\s+(\d{4})')
      .firstMatch(text);
  final american = RegExp(r'^([A-Za-z]{3})[a-z]*\.?\s+(\d{1,2}),?\s+(\d{4})')
      .firstMatch(text);
  int month(String name) => _months.indexOf(name.toLowerCase()) + 1;
  final (y, m, d, end) = switch ((iso, named, american)) {
    (final match?, _, _) => (
      int.parse(match[1]!),
      int.parse(match[2]!),
      int.parse(match[3]!),
      match.end,
    ),
    (_, final match?, _) => (
      int.parse(match[3]!),
      month(match[2]!),
      int.parse(match[1]!),
      match.end,
    ),
    (_, _, final match?) => (
      int.parse(match[3]!),
      month(match[1]!),
      int.parse(match[2]!),
      match.end,
    ),
    _ => (0, 0, 0, 0),
  };
  if (y < 1990 || m < 1 || m > 12) return null;
  final time = RegExp(r'(\d{1,2}):(\d{2})(?::(\d{2}))?\s*([AaPp][Mm])?')
      .firstMatch(text.substring(end));
  var hour = time == null ? 12 : int.parse(time[1]!);
  if (time?[4] != null) {
    hour = hour % 12 + (time![4]!.toLowerCase() == 'pm' ? 12 : 0);
  }
  final date = DateTime(
    y,
    m,
    d,
    hour,
    time == null ? 0 : int.parse(time[2]!),
    int.parse(time?[3] ?? '0'),
  );
  return date.month == m && date.day == d ? date : null;
}
