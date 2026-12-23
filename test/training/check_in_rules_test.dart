import 'package:flutter_test/flutter_test.dart';
import 'package:pal_app/models/check_in.dart';
import 'package:pal_app/models/muscle.dart';
import 'package:pal_app/services/training/check_in_rules.dart';
import 'package:pal_app/services/training/plan_builder.dart';
import 'package:pal_app/services/training/week_templates.dart';

import '../helpers.dart';

void main() {
  final plan = PlanBuilder(
    library: library,
    profile: gymProfile,
  ).build(templatesFor(4).first.on(defaultWeekdays(4)), now: DateTime(2026));

  CheckInAdvice advise(
    Map<MuscleGroup, Change> changes, {
    int days = 84,
    int done = 40,
    Map<MuscleGroup, double> strength = const {},
  }) => adviseFromPhotos(
    plan: plan,
    library: library,
    profile: gymProfile,
    days: days,
    changes: changes,
    sessionsPlanned: 48,
    sessionsDone: done,
    strength: strength,
  );

  test('an area that looks the same gets two more sets', () {
    final advice = advise({MuscleGroup.arms: Change.same});
    final proposal = advice.proposals.single;
    expect(proposal.group, MuscleGroup.arms);
    expect(proposal.toSets, proposal.fromSets + 2);
    final day = plan.dayById(proposal.dayId)!;
    final item = day.items.firstWhere(
      (item) => item.exerciseId == proposal.exerciseId,
    );
    expect(item.sets, proposal.fromSets);
    expect(
      library.exercise(item.exerciseId)!.primaryGroups,
      contains(MuscleGroup.arms),
    );
  });

  test('photos never change weight or reps', () {
    final advice = advise({
      for (final group in MuscleGroup.values) group: Change.same,
    });
    for (final proposal in advice.proposals) {
      expect(
        proposal.toJson().keys,
        unorderedEquals([
          'day',
          'exercise',
          'from',
          'to',
          'group',
          'why',
          'status',
        ]),
      );
    }
  });

  test('changes at most two things at a time', () {
    final advice = advise({
      MuscleGroup.arms: Change.same,
      MuscleGroup.chest: Change.same,
      MuscleGroup.shoulders: Change.same,
    });
    expect(advice.proposals.length, 2);
    expect(advice.notes.last, contains('can wait'));
  });

  test('visible progress changes nothing', () {
    final advice = advise({MuscleGroup.back: Change.more});
    expect(advice.proposals, isEmpty);
    expect(advice.notes.single, contains('stays as it is'));
  });

  test('unsure means no conclusion at all', () {
    final advice = advise({MuscleGroup.back: Change.unsure});
    expect(advice.proposals, isEmpty);
    expect(advice.notes, isEmpty);
  });

  test('less than eight weeks is too short to act on', () {
    final advice = advise({MuscleGroup.arms: Change.same}, days: 35);
    expect(advice.proposals, isEmpty);
    expect(advice.notes.single, contains('too short'));
  });

  test('missed sessions are named before sets are added', () {
    final advice = advise({MuscleGroup.arms: Change.same}, done: 20);
    expect(advice.proposals, isEmpty);
    expect(advice.notes.single, contains('20 of about 48'));
  });

  test('lifts that go up are left alone', () {
    final advice = advise(
      {MuscleGroup.chest: Change.same},
      strength: {MuscleGroup.chest: .08},
    );
    expect(advice.proposals, isEmpty);
    expect(advice.notes.single, contains('8%'));
  });
}
