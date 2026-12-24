import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pal_app/services/vision/recognition_api.dart';

import 'demo.dart';
import 'fake_camera.dart';
import 'shots.dart';

void main() {
  setUpAll(loadFonts);

  inEveryLook('scan a machine', (tester, look) async {
    await FakeCamera.use(PulldownScene(bright: look == Look.large));
    final api = FakeApi(
      scan: const ScanResult(ScanMatch.sure, ['lat_pulldown', 'cable_machine']),
    )..wait = Completer();
    await tester.openPal(
      () => demo(now: now, weeks: 6, api: api, profile: look.person),
    );
    await tester.tap(find.bySemanticsLabel('Scan equipment'));
    await tester.work();
    await tester.shot('scan_consent');
    await tester.go(find.text('Agree and scan'));
    await tester.shot('scan_camera');
    await tester.tap(find.bySemanticsLabel('Scan'));
    await tester.waitFor(find.text('Looking at it…'));
    await tester.shot('scan_looking');
    api.wait!.complete();
    await tester.waitFor(find.text('Yes, show me how'));
    await tester.shot('scan_sure');
    await tester.go(find.text('Yes, show me how'));
    await tester.shot('equipment');
    await tester.scroll(700);
    await tester.shot('equipment_2');
  });

  const answers = <(String, {ScanResult? scan, RecognitionProblem? problem})>[
    (
      'maybe',
      scan: ScanResult(ScanMatch.maybe, [
        'leg_press',
        'hack_squat',
        'smith_machine',
      ]),
      problem: null,
    ),
    (
      'other',
      scan: ScanResult(ScanMatch.other, [], otherName: 'Climbing rope'),
      problem: null,
    ),
    ('none', scan: ScanResult(ScanMatch.none, []), problem: null),
    ('offline', scan: null, problem: RecognitionProblem.offline),
    ('limit', scan: null, problem: RecognitionProblem.limit),
    ('failed', scan: null, problem: RecognitionProblem.failed),
  ];
  for (final (name, :scan, :problem) in answers) {
    inEveryLook('scan with the answer $name', (tester, look) async {
      await FakeCamera.use(const PulldownScene());
      await tester.openPal(
        () => demo(
          now: now,
          api: FakeApi(scan: scan, problem: problem),
          profile: look.person,
        ),
      );
      await tester.tap(find.bySemanticsLabel('Scan equipment'));
      await tester.work();
      await tester.go(find.text('Agree and scan'));
      await tester.tap(find.bySemanticsLabel('Scan'));
      await tester.work(12);
      await tester.shot('scan_$name');
    });
  }

  inEveryLook('scan without the camera', (tester, look) async {
    await FakeCamera.use(const PulldownScene(), problem: 'CameraAccessDenied');
    final api = FakeApi(
      scan: const ScanResult(ScanMatch.sure, ['lat_pulldown']),
    );
    final onPhone = FakeLibrary([
      (await tester.runAsync(() => paintedJpeg(const PulldownScene())))!,
    ])..problem = 'no_valid_image_uri';
    ImagePickerPlatform.instance = onPhone;
    await tester.openPal(() => demo(now: now, api: api, profile: look.person));
    await tester.tap(find.bySemanticsLabel('Scan equipment'));
    await tester.work();
    await tester.go(find.text('Agree and scan'));
    expect(find.textContaining('pick a photo'), findsOne);
    await tester.shot('scan_denied');
    await tester.tap(find.text('Photos'));
    await tester.waitFor(find.textContaining('could not open that photo'));
    await tester.shot('scan_photo_problem');
    onPhone.problem = null;
    await tester.tap(find.text('Photos'));
    await tester.waitFor(find.text('Yes, show me how'));
    expect(find.textContaining('could not open that photo'), findsNothing);
    await tester.tap(find.byTooltip('Close'));
    await tester.work();
    await tester.tap(find.bySemanticsLabel('Scan equipment'));
    await tester.work();
    await tester.go(find.text('By name'));
    await tester.shot('scan_by_name');
  });

  inEveryLook('scan in a build without a server', (tester, look) async {
    await tester.openPal(() => demo(now: now, profile: look.person));
    await tester.tap(find.bySemanticsLabel('Scan equipment'));
    await tester.work();
    await tester.shot('scan_no_server');
  });

  inEveryLook('a machine from the list, for the workout', (tester, look) async {
    final services = await tester.openPal(
      () => demo(now: now, weeks: 4, profile: look.person),
    );
    Future<List<String>> exercises() async => [
      for (final logged in (await tester.runAsync(
        services.workouts.active,
      ))!.exercises)
        logged.exerciseId,
    ];
    Future<void> choose(String name) async {
      await tester.enterText(find.byType(TextField), name);
      await tester.work();
      await tester.go(find.text(name).last);
    }

    await tester.tap(find.bySemanticsLabel('Scan equipment'));
    await tester.work();
    await choose('Lat pulldown');
    await tester.go(find.text('Start this workout'));
    expect(find.text('Lat Pulldown'), findsOne);
    final planned = await exercises();

    await tester.go(find.text('Scan'));
    await choose('Leg press');
    await tester.shot('equipment_other_day');
    await tester.go(find.text('Add it to this workout'));
    expect(find.text('Leg Press'), findsOne);
    expect(await exercises(), hasLength(planned.length + 1));
    await tester.shot('equipment_added');
  });
}
