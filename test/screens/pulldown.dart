/// What the website says about the lat pulldown, worked out by the app.
library;

import 'dart:convert';

import 'package:pal_app/models/plan.dart';
import 'package:pal_app/models/workout.dart';
import 'package:pal_app/services/training/trainer.dart';

import '../helpers.dart';
import 'demo.dart';
import 'shots.dart';

/// `flutter test tool/build_website.dart` writes this file for the website.
/// website_test.dart notices when it no longer fits the app.
const pulldownFile = 'server/src/pulldown.json';

/// The text of [pulldownFile]: the example person's half year up to today,
/// and where PAL puts the pin for every answer that a visitor can give.
Future<String> pulldown() async {
  const id = 'lat_pulldown';
  final services = await demo(now: now, weeks: 26);
  final plan = (await services.plans.active())!;
  final item = plan.days
      .expand((day) => day.items)
      .firstWhere((item) => item.exerciseId == id);
  final trainer = Trainer(library, gymProfile);
  // Newest first, as the app asks for them.
  final sessions = await services.workouts.sessions(id);

  Map<String, Object> said(
    List<ExerciseSession> before,
    DateTime day, [
    double? lifted,
  ]) {
    final target = trainer.target(item, before, now: day);
    // PAL has no number for the very first time. From then on, the person in
    // the example lifts what it says.
    assert(lifted == null || before.isEmpty || lifted == target.weightKg);
    final kg = lifted ?? target.weightKg!;
    return {
      'kg': kg == kg.roundToDouble() ? kg.round() : kg,
      'why': target.why.replaceAll('\u00a0', ' '),
    };
  }

  return _file({
    'sets': item.sets,
    'min': item.repMin,
    'max': item.repMax,
    'log': [
      for (final (i, session) in sessions.indexed.toList().reversed)
        {
          'date': _day(session.date),
          'reps': [for (final set in session.sets) set.reps],
          ...said(
            sessions.skip(i + 1).toList(),
            session.date,
            session.sets.first.weightKg,
          ),
        },
      {'date': _day(now), ...said(sessions, now)},
    ],
    'felt': [
      for (final effort in Effort.values)
        {'id': effort.name, 'label': effort.label, 'detail': effort.detail},
    ],
    'answers': [
      for (var reps = item.repMin - 3; reps <= item.repMax + 1; reps++)
        for (final effort in Effort.values)
          {
            'reps': reps,
            'felt': effort.name,
            ...said([_again(sessions.first, item, reps, effort)], now),
          },
    ],
  });
}

/// The last session once more, with the same reps in every set.
ExerciseSession _again(
  ExerciseSession last,
  PlanItem item,
  int reps,
  Effort effort,
) => ExerciseSession(
  workoutId: last.workoutId,
  date: last.date,
  effort: effort,
  plannedSets: item.sets,
  sets: [
    for (var i = 0; i < item.sets; i++)
      LoggedSet(id: i, reps: reps, weightKg: last.sets.first.weightKg),
  ],
);

String _day(DateTime date) => date.toIso8601String().substring(0, 10);

/// JSON with one entry per line, so that a change is easy to read.
String _file(Map<String, Object> data) {
  String text(Object value) => value is List
      ? '[\n    ${value.map(jsonEncode).join(',\n    ')}\n  ]'
      : jsonEncode(value);
  final lines = [
    for (final MapEntry(:key, :value) in data.entries)
      '  "$key": ${text(value)}',
  ];
  return '{\n${lines.join(',\n')}\n}\n';
}
