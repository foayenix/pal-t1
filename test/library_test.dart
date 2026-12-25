import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pal_app/models/exercise.dart';
import 'package:pal_app/models/muscle.dart';
import 'package:pal_app/models/profile.dart';
import 'package:path/path.dart' as p;

import 'helpers.dart';

void main() {
  test('every id is unique and every reference points to something', () {
    final ids = library.exercises.map((e) => e.id).toSet();
    expect(ids.length, library.exercises.length);
    expect(library.allEquipmentIds.length, library.equipment.length);
    for (final exercise in library.exercises) {
      for (final id in exercise.needs.expand((need) => need)) {
        expect(
          library.equipmentById(id),
          isNotNull,
          reason: '${exercise.id}: $id',
        );
      }
      if (exercise.harder != null) {
        expect(
          library.exercise(exercise.harder),
          isNotNull,
          reason: exercise.id,
        );
      }
      expect(exercise.primary, isNotEmpty, reason: exercise.id);
      expect(
        exercise.primary.toSet().intersection(exercise.secondary.toSet()),
        isEmpty,
        reason: exercise.id,
      );
    }
    for (final equipment in library.equipment) {
      for (final id in equipment.covers) {
        expect(library.equipmentById(id), isNotNull, reason: equipment.id);
      }
      expect(
        library.exercisesFor(equipment.id),
        isNotEmpty,
        reason: '${equipment.id} is recognised but has no exercise',
      );
    }
  });

  test('every exercise explains itself in short steps', () {
    for (final exercise in library.exercises) {
      expect(
        exercise.steps.length,
        inInclusiveRange(3, 5),
        reason: exercise.id,
      );
      expect(
        exercise.mistakes.length,
        inInclusiveRange(2, 3),
        reason: exercise.id,
      );
      for (final line in [
        ...exercise.steps,
        ...exercise.mistakes,
        exercise.feel,
      ]) {
        expect(line.length, lessThan(130), reason: '${exercise.id}: $line');
        expect(line, endsWith('.'), reason: '${exercise.id}: $line');
      }
    }
  });

  test('every drawing is there, and none is left over', () {
    expect(
      {
        for (final file in Directory('assets/exercises').listSync())
          if (p.extension(file.path) == '.webp') p.basename(file.path),
      },
      {
        for (final exercise in library.exercises)
          for (var i = 1; i <= exercise.pictures; i++) '${exercise.id}_$i.webp',
      },
    );
    expect(
      library.exercises.where((e) => e.pictures > 0).length,
      greaterThan(100),
    );
  });

  test('every muscle has at least one direct exercise', () {
    for (final muscle in Muscle.values) {
      expect(
        library.exercises.where((e) => e.primary.contains(muscle)),
        isNotEmpty,
        reason: muscle.id,
      );
    }
  });

  test('an adjustable bench counts as a flat one, a rack as a pull-up bar', () {
    final usable = library.usable({
      'adjustable_bench',
      'dumbbells',
      'squat_rack',
    });
    expect(library.exercise('dumbbell_bench_press')!.canDoWith(usable), isTrue);
    expect(library.exercise('pull_up')!.canDoWith(usable), isTrue);
    expect(library.exercise('barbell_bench_press')!.canDoWith(usable), isFalse);
  });

  test('no equipment means bodyweight exercises only', () {
    final none = library.available(
      const Profile(access: GymAccess.none, equipment: {'barbell'}),
    );
    final possible = library.exercises.where((e) => e.canDoWith(none));
    expect(possible, isNotEmpty);
    expect(possible.every((e) => e.load == LoadType.bodyweight), isTrue);
  });

  test('search finds words in names, other names and muscles', () {
    Iterable<String> find(String query) =>
        library.exercises.where((e) => e.matches(query)).map((e) => e.id);
    expect(find('bench press'), contains('barbell_bench_press'));
    expect(
      find('RDL'),
      containsAll(['romanian_deadlift', 'dumbbell_romanian_deadlift']),
    );
    expect(find('biceps curl'), contains('dumbbell_curl'));
    expect(find('zzz'), isEmpty);
  });
}
