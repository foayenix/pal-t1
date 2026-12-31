import 'dart:io';

import 'package:pal_app/models/library.dart';
import 'package:pal_app/models/profile.dart';
import 'package:pal_app/models/workout.dart';
import 'package:pal_app/repositories/app_database.dart';
import 'package:pal_app/services/reminders/reminder_plan.dart';
import 'package:pal_app/services/reminders/reminders.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// The library that ships with the app.
final Library library = Library.parse(
  exercisesJson: File('assets/data/exercises.json').readAsStringSync(),
  equipmentJson: File('assets/data/equipment.json').readAsStringSync(),
);

/// Someone who trains in a gym with everything in it.
final Profile gymProfile = Profile(
  equipment: library.allEquipmentIds,
  experience: Experience.regular,
);

/// A fresh database in memory.
Future<Database> openTestDatabase() {
  sqfliteFfiInit();
  return openAppDatabase(
    inMemoryDatabasePath,
    factory: createDatabaseFactoryFfi(noIsolate: true),
  );
}

/// A phone that remembers what it was told to say.
class FakeReminders extends Reminders {
  /// What the person answers, or has set in the phone's settings.
  bool agrees = true;
  bool asked = false;
  int openedSettings = 0;
  List<Reminder> set = const [];

  @override
  Future<bool> allowed() async => asked && agrees;

  @override
  Future<bool> ask() async {
    asked = true;
    return agrees;
  }

  @override
  Future<void> openSettings() async => openedSettings++;

  @override
  Future<void> replace(List<Reminder> next) async => set = next;
}

Target target({
  int sets = 3,
  int repMin = 6,
  int repMax = 10,
  int? aim,
  double? kg,
}) => Target(
  sets: sets,
  repMin: repMin,
  repMax: repMax,
  aim: aim ?? repMin,
  rest: 120,
  weightKg: kg,
  reason: TargetReason.custom,
  why: 'Test',
);
