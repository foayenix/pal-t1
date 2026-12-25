import 'package:flutter_test/flutter_test.dart';
import 'package:pal_app/models/exercise.dart';
import 'package:pal_app/models/muscle.dart';
import 'package:pal_app/models/plan.dart';
import 'package:pal_app/models/profile.dart';
import 'package:pal_app/services/training/plan_builder.dart';
import 'package:pal_app/services/training/volume.dart';
import 'package:pal_app/services/training/week_templates.dart';

import '../helpers.dart';

final _now = DateTime(2026, 1, 5);
final _gym = library.allEquipmentIds;

Plan _build(Profile profile, List<DayFocus> week) =>
    PlanBuilder(library: library, profile: profile).build(week, now: _now);

Iterable<Exercise> _exercises(PlanDay day) =>
    day.items.map((item) => library.exercise(item.exerciseId)!);

int _directSets(PlanDay day, Muscle muscle) => day.items
    .where(
      (item) => library.exercise(item.exerciseId)!.primary.contains(muscle),
    )
    .fold(0, (sum, item) => sum + item.sets);

void main() {
  group('arms and shoulders, then back and arms', () {
    final plan = _build(
      Profile(experience: Experience.regular, equipment: _gym),
      const [
        DayFocus(DateTime.monday, [MuscleGroup.arms, MuscleGroup.shoulders]),
        DayFocus(DateTime.tuesday, [MuscleGroup.back, MuscleGroup.arms]),
        DayFocus(DateTime.thursday, [MuscleGroup.legs, MuscleGroup.core]),
        DayFocus(DateTime.friday, [MuscleGroup.chest, MuscleGroup.shoulders]),
      ],
    );
    final monday = plan.days[0];
    final tuesday = plan.days[1];

    test('keeps the names and days the person chose', () {
      expect(plan.days.map((d) => d.name), [
        'Arms + Shoulders',
        'Back + Arms',
        'Legs + Core',
        'Chest + Shoulders',
      ]);
    });

    test('gives each day the arm muscle its other lifts already use', () {
      expect(
        _directSets(monday, Muscle.triceps),
        greaterThan(_directSets(monday, Muscle.biceps)),
      );
      expect(
        _directSets(tuesday, Muscle.biceps),
        greaterThan(_directSets(tuesday, Muscle.triceps)),
      );
      expect(monday.focus, contains('Tuesday'));
      expect(tuesday.focus, contains('Monday'));
      expect(findOverlaps(plan, library), isEmpty);
    });

    test('only trains what the day is for', () {
      for (final exercise in _exercises(tuesday)) {
        expect(
          exercise.primaryGroups,
          anyElement(isIn([MuscleGroup.back, MuscleGroup.arms])),
          reason: exercise.id,
        );
      }
    });

    test('puts lifts that train several muscles first', () {
      for (final day in plan.days) {
        final compound = _exercises(day).map((e) => e.compound).toList();
        expect(compound.first, isTrue, reason: day.name);
        final firstIsolation = compound.indexOf(false);
        final upTo = firstIsolation == -1 ? compound.length : firstIsolation;
        expect(compound.skip(upTo), everyElement(isFalse), reason: day.name);
      }
    });
  });

  test('arm days with rest in between are split evenly', () {
    final plan = _build(
      Profile(experience: Experience.regular, equipment: _gym),
      const [
        DayFocus(DateTime.monday, [MuscleGroup.shoulders, MuscleGroup.arms]),
        DayFocus(DateTime.thursday, [MuscleGroup.back, MuscleGroup.arms]),
      ],
    );
    expect(plan.days.map((d) => d.focus), everyElement(isNull));
  });

  test('every kind of answer gives a plan that keeps its promises', () {
    const home = {'dumbbells', 'adjustable_bench', 'pull_up_bar'};
    for (final goal in Goal.values) {
      for (final experience in Experience.values) {
        for (final minutes in [30, 45, 60, 90]) {
          for (final equipment in [_gym, home, <String>{}]) {
            for (var count = 1; count <= 6; count++) {
              for (final template in templatesFor(count)) {
                final profile = Profile(
                  goal: goal,
                  experience: experience,
                  minutes: minutes,
                  access: equipment.isEmpty ? GymAccess.none : GymAccess.home,
                  equipment: equipment,
                );
                final plan = _build(
                  profile,
                  template.on(defaultWeekdays(count)),
                );
                _check(
                  plan,
                  profile,
                  '$goal $experience $minutes min '
                  '${equipment.length} items, ${template.name} x$count',
                );
              }
            }
          }
        }
      }
    }
  });

  test('the same answers give the same plan', () {
    final profile = Profile(equipment: _gym);
    final week = templatesFor(4).first.on(defaultWeekdays(4));
    expect(_build(profile, week).toJson(), _build(profile, week).toJson());
  });

  test('a full gym covers every area at least twice a week on four days', () {
    final plan = _build(
      Profile(experience: Experience.regular, equipment: _gym),
      templatesFor(4).first.on(defaultWeekdays(4)),
    );
    for (final group in MuscleGroup.values) {
      final days = plan.days.where((day) {
        final sets = plannedSets(day.items, library);
        return group.muscles.fold(0.0, (sum, m) => sum + (sets[m] ?? 0)) >= 3;
      });
      expect(days.length, greaterThanOrEqualTo(2), reason: group.label);
    }
    expect(missingGroups(plan, library), isEmpty);
  });

  test('a strength plan is built on heavy main lifts with long rests', () {
    final plan = _build(
      Profile(
        goal: Goal.strength,
        experience: Experience.regular,
        equipment: _gym,
        minutes: 75,
      ),
      templatesFor(4).first.on(defaultWeekdays(4)),
    );
    for (final day in plan.days) {
      final first = day.items.first;
      expect(
        library.exercise(first.exerciseId)!.main,
        isTrue,
        reason: day.name,
      );
      expect(first.repMax, 6);
      expect(first.rest, 180);
    }
  });

  test('extra sets for a lagging muscle end up in the plan', () {
    final profile = Profile(experience: Experience.regular, equipment: _gym);
    final week = templatesFor(4).first.on(defaultWeekdays(4));
    double chest(Map<Muscle, int> extra) => weeklyPlanSets(
      PlanBuilder(
        library: library,
        profile: profile,
        extraSets: extra,
      ).build(week, now: _now),
      library,
    )[Muscle.chest]!;
    expect(chest({Muscle.chest: 6}), greaterThan(chest({})));
  });

  test('plans survive being saved and loaded', () {
    final plan = _build(
      Profile(equipment: _gym),
      templatesFor(3).first.on(defaultWeekdays(3)),
    );
    expect(Plan.fromJson(plan.toJson()).toJson(), plan.toJson());
  });
}

void _check(Plan plan, Profile profile, String reason) {
  final usable = library.available(profile);
  for (final day in plan.days) {
    final where = '$reason, ${day.name}';
    final ids = day.items.map((item) => item.exerciseId);
    expect(ids.toSet().length, ids.length, reason: '$where repeats itself');
    expect(
      PlanBuilder.secondsFor(day.items, library),
      lessThanOrEqualTo(profile.minutes * 60),
      reason: '$where takes too long',
    );
    for (final item in day.items) {
      final exercise = library.exercise(item.exerciseId)!;
      expect(
        exercise.canDoWith(usable),
        isTrue,
        reason: '$where needs equipment the person does not have',
      );
      expect(item.sets, inInclusiveRange(2, 5), reason: where);
      expect(item.repMin, lessThanOrEqualTo(item.repMax), reason: where);
    }
    // Without anything to pull on there is little to do for a back.
    final possible = day.groups.any(
      (group) => group != MuscleGroup.back || usable.isNotEmpty,
    );
    if (possible) expect(day.items, isNotEmpty, reason: '$where is empty');

    // With a full gym and enough time, every area on the list gets an
    // exercise of its own.
    if (usable.length > 10 && profile.minutes >= 60 && day.groups.length <= 4) {
      for (final group in day.groups) {
        expect(
          _exercises(day).any((e) => e.primaryGroups.contains(group)),
          isTrue,
          reason: '$where has nothing for ${group.label}',
        );
      }
    }
  }
  // Squats, lunges and hip hinges all train glutes, so those run over a bit.
  final (_, cap) = weeklyRange(profile.experience);
  for (final entry in weeklyPlanSets(plan, library).entries) {
    expect(
      entry.value,
      lessThanOrEqualTo(cap + 6),
      reason: '$reason: ${entry.key.id} gets ${entry.value} sets',
    );
  }
}
