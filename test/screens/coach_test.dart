import 'dart:convert';
import 'dart:io';

import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;
import 'package:pal_app/models/plan.dart';
import 'package:pal_app/models/profile.dart';
import 'package:pal_app/services/import/past_workouts.dart';
import 'package:pal_app/services/import/workout_file.dart';
import 'package:pal_app/services/pal_services.dart';

import '../data/import_test.dart' show strong;
import '../helpers.dart';
import 'demo.dart';
import 'shots.dart';

void main() {
  setUpAll(loadFonts);

  inEveryLook('the coach and a lift that stands still', (tester, look) async {
    final services = await tester.openPal(
      () => _still(
        look.person.copyWith(
          quiet: {'lighter': now.add(const Duration(days: 9))},
        ),
      ),
    );
    expect(
      find.text('Barbell Overhead Press is lighter this time'),
      findsNothing,
    );
    await tester.shot('coach_stuck');
    final before = (await tester.runAsync(services.plans.active))!;
    await tester.go(find.text('Trade it'));
    await tester.shot('coach_trade');
    await tester.go(find.textContaining(', trains'));
    await tester.waitFor(find.textContaining('takes its place'));
    await tester.shot('coach_traded');
    // One remark a day is enough.
    expect(find.text('Coach'), findsNothing);
    final after = (await tester.runAsync(services.plans.active))!;
    Set<String> ids(Plan plan) => {
      for (final day in plan.days)
        for (final item in day.items) '${day.id} ${item.exerciseId}',
    };
    expect(ids(after).difference(ids(before)), hasLength(1));
  });

  inEveryLook('the coach on a lighter day', (tester, look) async {
    final services = await tester.openPal(() => _still(look.person));
    expect(find.text('Coach'), findsOne);
    expect(find.textContaining('lifts are lighter this time'), findsOne);
    await tester.shot('coach_lighter');
    // Off means off, and on brings it back.
    for (final shown in [false, true]) {
      await tester.tap(find.text('You'));
      await tester.work();
      await tester.go(find.text('Coach'));
      await tester.tap(find.text('Today'));
      await tester.work();
      expect(find.text('Coach'), shown ? findsOne : findsNothing);
    }
    await tester.go(find.text('Not now'));
    expect(find.text('Coach'), findsNothing);
    final quiet = (await tester.runAsync(services.settings.loadProfile))!.quiet;
    expect(quiet.keys, {'lighter', 'coach'});
  });

  inEveryLook('workouts from another app', (tester, look) async {
    final services = await tester.openPal(() async {
      final services = await demo(now: now, profile: look.person);
      // The demo trained yesterday.
      for (final workout in await services.workouts.finished()) {
        await services.workouts.delete(workout.id);
      }
      return services;
    });
    final picker = _FilePicker();
    FilePickerPlatform.instance = picker;
    await tester.shot('today_offer');
    await tester.go(find.text('Bring them'));
    await tester.shot('import_start');

    // Closing the window changes nothing.
    await tester.go(find.text('Choose the file'));
    expect(find.text('Choose the file'), findsOne);

    picker.picked = File('${services.cache.path}/list.csv')
      ..writeAsStringSync('Name,Price\nMilk,2');
    await tester.go(find.text('Choose the file'));
    await tester.waitFor(find.textContaining('found no workouts'));
    await tester.shot('import_wrong_file');
    expect(services.cache.listSync(), isEmpty);

    picker.picked = File('${services.cache.path}/strong.csv')
      ..writeAsBytesSync(utf8.encode(strong));
    await tester.go(find.text('Choose the file'));
    await tester.waitFor(find.text('Add 2 workouts'));
    await tester.shot('import_found');
    expect(services.cache.listSync(), isEmpty);
    await tester.go(find.text('Pounds'));
    await tester.go(find.text('My Own Thing'));
    await tester.go(find.text('Goblet Squat'));
    expect(find.text('PAL does not know these'), findsNothing);
    await tester.shot('import_matched');
    await tester.go(find.text('Plank'));
    await tester.shot('import_change');
    await tester.go(find.text('Leave it out'));
    expect(find.text('PAL does not know these'), findsOne);
    await tester.go(find.text('Plank'));
    await tester.enterText(find.byType(TextField), 'plan');
    await tester.work();
    await tester.go(find.text('Plank'));
    await tester.go(find.text('Add 2 workouts'));
    await tester.waitFor(find.textContaining('2 workouts added.'));

    final [legs, push] = (await tester.runAsync(services.workouts.finished))!;
    expect(legs.name, 'Legs');
    expect(push.exercises.map((e) => e.exerciseId), [
      'barbell_bench_press',
      'plank',
      'goblet_squat',
    ]);
    expect(
      push.exercises.first.workingSets.first.weightKg,
      closeTo(80 * .45359237, .001),
    );

    await tester.tap(find.text('Progress'));
    await tester.work();
    await tester.go(find.text('Log'));
    await tester.shot('import_log');
    // The message covers the list until it goes.
    await tester.pump(const Duration(seconds: 6));
    await tester.work();
    await tester.go(find.text('Push, heavy'));
    await tester.shot('import_report');
    await tester.tap(find.byTooltip('Back').hitTestable());
    await tester.work();

    // The same file again has nothing new, and all of it can go.
    await tester.tap(find.text('You'));
    await tester.work();
    await tester.go(find.text('Bring workouts from another app'));
    picker.picked!.writeAsStringSync(strong);
    await tester.reach(find.text('Remove what I brought before'));
    await tester.shot('import_again');
    await tester.go(find.text('Choose the file'));
    await tester.waitFor(find.text('Nothing new to add'));
    await tester.tap(find.byTooltip('Back').hitTestable());
    await tester.work();
    await tester.go(find.text('Bring workouts from another app'));
    await tester.go(find.text('Remove what I brought before'));
    await tester.tap(find.text('Remove'));
    await tester.waitFor(find.text('Removed.'));
    expect(await tester.runAsync(services.workouts.finished), isEmpty);
  });
}

/// Three months of every planned day, always the same after the first week.
Future<PalServices> _still(Profile person) async {
  final services = await demo(now: now, profile: person);
  final plan = (await services.plans.active())!;
  await services.workouts.addPast([
    for (var week = 12; week >= 0; week--)
      for (final day in plan.days)
        if (DateTime(2027, 3, 8 - week * 7 + day.weekday - 1, 18) case final at
            when at.isBefore(now))
          PastWorkout(
            name: day.name,
            startedAt: at,
            finishedAt: at.add(const Duration(hours: 1)),
            exercises: [
              for (final item in day.items)
                (
                  item.exerciseId,
                  [
                    for (var i = 0; i < item.sets; i++)
                      (
                        weightKg: library.exercise(item.exerciseId)!.usesWeight
                            ? week == 12
                                  ? 42.5
                                  : 40.0
                            : null,
                        reps: item.repMin,
                        warmup: false,
                      ),
                  ],
                ),
            ],
          ),
  ], GymApp.hevy);
  return services;
}

class _FilePicker extends FilePickerPlatform {
  File? picked;

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async => picked == null ? null : _PickedFile(picked!.uri);
}

final class _PickedFile extends PlatformFile {
  _PickedFile(this.uri);

  @override
  final Uri uri;

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
