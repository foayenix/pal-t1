import 'dart:convert';

import 'equipment.dart';
import 'exercise.dart';
import 'profile.dart';

/// Every exercise and piece of equipment PAL knows, from assets/data.
class Library {
  Library(List<Exercise> exercises, List<Equipment> equipment)
      : exercises = List.unmodifiable(exercises),
        equipment = List.unmodifiable(equipment),
        _exercises = {for (final e in exercises) e.id: e},
        _equipment = {for (final e in equipment) e.id: e};

  factory Library.parse({
    required String exercisesJson,
    required String equipmentJson,
  }) =>
      Library(
        [
          for (final item in jsonDecode(exercisesJson) as List)
            Exercise.fromJson(item as Map<String, dynamic>),
        ],
        [
          for (final item in jsonDecode(equipmentJson) as List)
            Equipment.fromJson(item as Map<String, dynamic>),
        ],
      );

  final List<Exercise> exercises;
  final List<Equipment> equipment;
  final Map<String, Exercise> _exercises;
  final Map<String, Equipment> _equipment;

  Exercise? exercise(String? id) => _exercises[id];

  Equipment? equipmentById(String? id) => _equipment[id];

  /// [owned] plus everything it can stand in for.
  Set<String> usable(Set<String> owned) => {
        for (final id in owned) ...[id, ...?_equipment[id]?.covers],
      };

  /// What someone can use, given how they answered the equipment question.
  Set<String> available(Profile profile) => switch (profile.access) {
        GymAccess.none => const {},
        _ => usable(profile.equipment),
      };

  Set<String> get allEquipmentIds => _equipment.keys.toSet();

  List<Exercise> exercisesFor(String equipmentId) => exercises
      .where((exercise) => exercise.usesEquipment(equipmentId))
      .toList()
    ..sort((a, b) => b.rank.compareTo(a.rank));
}
