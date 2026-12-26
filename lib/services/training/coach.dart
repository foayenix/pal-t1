import 'dart:math';

import '../../core/utils/format.dart';
import '../../models/exercise.dart';
import '../../models/library.dart';
import '../../models/plan.dart';
import '../../models/workout.dart';
import 'lifts.dart';

/// What the coach can talk about, the most urgent first.
enum CoachTopic {
  /// No workout for a while.
  away,

  /// PAL takes weight off a lift today to get past a standstill.
  lighter,

  /// A lift that has not moved for weeks.
  stuck,

  /// Fewer workouts than the plan has.
  fewer,

  /// A lift that is better than ever.
  stronger,
}

/// One thing worth saying before a workout.
class CoachNote {
  const CoachNote(
    this.topic, {
    required this.title,
    required this.text,
    this.exercise,
    this.dayId,
  });

  final CoachTopic topic;
  final String title;
  final String text;

  /// The lift it is about, if any.
  final Exercise? exercise;

  /// The plan day that has [exercise], when trading it is the advice.
  final String? dayId;

  /// Under which name the person can wave it away.
  String get key =>
      exercise == null ? topic.name : '${topic.name}:${exercise!.id}';
}

/// Speaks up for someone who trains alone, using nothing but the plan and the
/// log. docs/TRAINING.md explains each rule.
class Coach {
  const Coach({
    required this.plan,
    required this.library,
    required this.workouts,
    required this.now,
    this.bodyKg,
    this.today = const [],
  });

  final Plan plan;
  final Library library;

  /// Newest first.
  final List<Workout> workouts;
  final DateTime now;
  final double? bodyKg;

  /// The exercises of the next workout, with what PAL asks for.
  final List<(String exerciseId, Target target)> today;

  /// How long a lift has to stand still, in days and in sessions. PAL's own
  /// lighter week and the way back up fit into this.
  static const _stuckDays = 42;
  static const _stuckSessions = 6;

  /// A break this long starts a lift over.
  static const _breakDays = 28;

  /// A better estimate than this is a better lift, and not a rounding.
  static const _better = 1.005;

  /// The first note that is not in [quiet], or null when all is well and
  /// nothing is new.
  CoachNote? note({Set<String> quiet = const {}}) {
    if (workouts.isEmpty) return null;
    for (final find in [_away, _lighter, _stuck, _fewer, _stronger]) {
      for (final note in find()) {
        if (!quiet.contains(note.key)) return note;
      }
    }
    return null;
  }

  Iterable<CoachNote> _away() sync* {
    final days = daysBetween(workouts.first.startedAt, now);
    if (days < 5) return;
    // Nobody missed a day of a plan that they did not have yet.
    final since = min(days - 1, daysBetween(plan.createdAt, now));
    var missed = 0;
    for (var ago = since; ago > 0; ago--) {
      if (plan.trainsOn(DateTime(now.year, now.month, now.day - ago).weekday)) {
        missed++;
      }
    }
    if (missed < 2) return;
    yield CoachNote(
      CoachTopic.away,
      title: '${span(days)} without a workout',
      text: days > 14
          ? 'PAL starts you lighter on purpose, so today will feel easy. Do '
                'not make up for what you missed. Just do this one.'
          : 'Do not make up for what you missed. Do this one, and if you '
                'have no time, do only the first two exercises. That still '
                'beats another day off.',
    );
  }

  Iterable<CoachNote> _lighter() sync* {
    final lighter = [
      for (final (id, target) in today)
        if (target.reason case TargetReason.plateau || TargetReason.backOff)
          if (library.exercise(id) case final exercise?
              when exercise.load != LoadType.assisted)
            (exercise, target.reason),
    ];
    if (lighter.isEmpty) return;
    final (exercise, reason) = lighter.first;
    yield CoachNote(
      CoachTopic.lighter,
      title: lighter.length == 1
          ? '${exercise.name} is lighter this time'
          : '${lighter.length} lifts are lighter this time',
      text:
          '${reason == TargetReason.plateau ? 'You were not moving at the old weight.' : 'The old weight cost you too many reps.'} '
          'This is the run-up, not a step back: make every rep clean and '
          'stop with some left.',
    );
  }

  Iterable<CoachNote> _stuck() sync* {
    final lifts = {
      for (final lift in liftProgress(workouts, library, bodyKg: bodyKg))
        lift.exercise.id: lift,
    };
    final found = <(int, CoachNote)>[];
    for (final day in plan.days) {
      for (final item in day.items) {
        final lift = lifts[item.exerciseId];
        if (lift == null || !lift.estimated) continue;
        final days = _standstill(lift);
        if (days == null) continue;
        found.add((
          days + (lift.exercise.main ? 1000 : 0),
          _adviceFor(lift, days, day.id),
        ));
      }
    }
    found.sort((a, b) => b.$1.compareTo(a.$1));
    yield* found.map((entry) => entry.$2);
  }

  /// Days since the best session of [lift], or null when it still moves.
  int? _standstill(LiftProgress lift) {
    final recent = <ExerciseSession>[];
    for (final session in lift.sessions) {
      final later = recent.isEmpty ? now : recent.last.date;
      if (daysBetween(session.date, later) > _breakDays) break;
      recent.add(session);
    }
    if (recent.length <= _stuckSessions) return null;
    final values = progressOf(lift.exercise, recent, bodyKg: bodyKg).values;
    // A session without a usable set has no value.
    if (values.length != recent.length) return null;
    var best = 0;
    for (var i = 1; i < values.length; i++) {
      if (values[i] > values[best] * _better) best = i;
    }
    final since = recent.length - 1 - best;
    final days = daysBetween(recent[since].date, recent.first.date);
    return since >= _stuckSessions && days >= _stuckDays ? days : null;
  }

  CoachNote _adviceFor(LiftProgress lift, int days, String dayId) {
    final (:done, :planned) = _lastWeeks();
    final efforts = [
      for (final session in lift.sessions.take(3)) _effortOf(session, lift),
    ];
    final easy = efforts.where((effort) => effort == Effort.easy).length;
    final name = lift.exercise.name;
    final title = '$name has not moved for ${span(days)}';
    if (planned > 0 && done < planned * .7) {
      return CoachNote(
        CoachTopic.stuck,
        exercise: lift.exercise,
        title: title,
        text:
            'You did $done of $planned planned workouts in the last four '
            'weeks. Fix that before you change the exercise.',
      );
    }
    if (easy >= 2) {
      return CoachNote(
        CoachTopic.stuck,
        exercise: lift.exercise,
        title: title,
        text:
            'And you called it easy in $easy of the last ${efforts.length} '
            'workouts. Take the weight that PAL asks for, even if you may '
            'miss a rep.',
      );
    }
    return CoachNote(
      CoachTopic.stuck,
      exercise: lift.exercise,
      dayId: dayId,
      title: title,
      text:
          '${planned > 0 ? 'You showed up, so it is not that. Change something: trade' : 'Time to change something: trade'} '
          'it for a similar lift for six weeks. If you sleep or eat too '
          'little, start there.',
    );
  }

  Effort? _effortOf(ExerciseSession session, LiftProgress lift) {
    for (final workout in workouts) {
      if (workout.id != session.workoutId) continue;
      for (final logged in workout.exercises) {
        if (logged.exerciseId == lift.exercise.id) return logged.effort;
      }
    }
    return null;
  }

  Iterable<CoachNote> _fewer() sync* {
    final (:done, :planned) = _lastWeeks();
    if (planned < 6 || done >= planned * .6) return;
    yield CoachNote(
      CoachTopic.fewer,
      title: '$done of $planned workouts in the last four weeks',
      text:
          'A plan with fewer days that you finish does more for you than this '
          'one half done. Pick the days that you can keep.',
    );
  }

  /// Workouts done and planned in the last four weeks. Nothing is planned until
  /// the plan is two weeks old.
  ({int done, int planned}) _lastWeeks() {
    final age = daysBetween(plan.createdAt, now);
    if (age < 14) return (done: 0, planned: 0);
    final days = age < 28 ? age : 28;
    final done = {
      for (final workout in workouts)
        if (daysBetween(workout.startedAt, now) case final ago
            when ago > 0 && ago <= days)
          ago,
    }.length;
    return (done: done, planned: (days / 7 * plan.days.length).round());
  }

  Iterable<CoachNote> _stronger() sync* {
    final last = workouts.first;
    if (daysBetween(last.startedAt, now) > 7) return;
    LiftProgress? most;
    for (final lift in liftProgress(workouts, library, bodyKg: bodyKg)) {
      final values = lift.values;
      final before = values.take(values.length - 1);
      if (lift.sessions.first.workoutId != last.id ||
          (lift.change ?? 0) < .05 ||
          before.any((value) => values.last <= value * _better)) {
        continue;
      }
      if (most == null || lift.change! > most.change!) most = lift;
    }
    if (most == null) return;
    yield CoachNote(
      CoachTopic.stronger,
      exercise: most.exercise,
      title: 'Your best ${most.exercise.name} so far',
      text:
          'Last time you were ${(most.change! * 100).round()}% stronger than '
          'when you started. Whatever you are doing, keep doing it.',
    );
  }
}
