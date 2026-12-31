import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pal_app/features/progress/before_after.dart';

import 'demo.dart';
import 'fake_camera.dart';
import 'shots.dart';

/// Three photos someone took before PAL, with the date in each file.
Future<List<Uint8List>> oldPhotos() async => [
  for (final (i, date) in ['2026:03:01', '2026:09:01', '2027:01:01'].indexed)
    img.injectJpgExif(
      await paintedJpeg(MannequinScene(growth: i / 2)),
      img.ExifData()..exifIfd['DateTimeOriginal'] = '$date 08:00:00',
    )!,
];

void main() {
  setUpAll(loadFonts);

  inEveryLook('old photos for a start', (tester, look) async {
    final services = await tester.openPal(
      () => demo(now: now, profile: look.person),
    );
    Future<List<DateTime>> dates() async => [
      for (final photo in (await tester.runAsync(services.progress.photos))!)
        photo.takenAt,
    ];
    final onPhone = FakeLibrary((await tester.runAsync(oldPhotos))!);
    ImagePickerPlatform.instance = onPhone;
    final import = find.text('Add photos you already have');
    await tester.tap(find.text('Progress'));
    await tester.work(8);

    // Some have to be downloaded first.
    final download = onPhone.wait = Completer();
    await tester.go(import);
    expect(find.text('Getting your photos…'), findsOne);
    await tester.shot('import_waiting');
    download.complete();

    await tester.waitFor(find.text('Photo 1 of 3'));
    await tester.go(find.text('1 Mar 2026'));
    await tester.shot('import_date');
    final day = tester.renderObject<RenderBox>(find.text('22'));
    expect(day.getMaxIntrinsicWidth(100), lessThanOrEqualTo(day.size.width));
    await tester.go(find.text('22'));
    await tester.go(find.text('OK'));
    expect(find.text('22 Mar 2026'), findsOne);
    await tester.go(find.text('Add photo'));
    // The first photo has replaced the page the import started from.
    await tester.waitFor(find.text('Photo 2 of 3'));
    await tester.shot('import');
    await tester.go(find.text('Leave this one out'));
    await tester.waitFor(find.text('Photo 3 of 3'));
    await tester.go(find.text('Add photo'));
    await tester.waitFor(find.textContaining('2 of 3 photos added.'));
    await tester.shot('imported');
    final both = [DateTime(2027, 1, 1, 8), DateTime(2026, 3, 22, 8)];
    expect(await dates(), both);
    await tester.pump(const Duration(seconds: 5));

    // Closing the question ends it, however many are left.
    await tester.go(import);
    await tester.waitFor(find.text('Photo 1 of 3'));
    await tester.tapAt(const Offset(180, 12));
    await tester.work();
    expect(find.textContaining('of 3'), findsNothing);
    expect(await dates(), both);

    onPhone.problem = 'missing_valid_image_uri';
    await tester.go(import);
    await tester.waitFor(find.textContaining('could not open one of those'));
    await tester.shot('import_problem');
    expect(import, findsOne);
  });

  inEveryLook('an old photo without a date', (tester, look) async {
    final services = await tester.openPal(
      () => demo(now: now, profile: look.person),
    );
    ImagePickerPlatform.instance = FakeLibrary([
      (await tester.runAsync(() => paintedJpeg(const MannequinScene())))!,
    ]);
    await tester.tap(find.text('Progress'));
    await tester.work(8);
    await tester.go(find.text('Add photos you already have'));
    await tester.waitFor(find.text('Pick the day it was taken'));
    await tester.shot('import_no_date');
    // Never today without asking.
    await tester.go(find.text('Add photo'));
    expect(await tester.runAsync(services.progress.photos), isEmpty);
    await tester.go(find.text('Pick the day it was taken'));
    await tester.go(find.text('2'));
    await tester.go(find.text('OK'));
    await tester.go(find.text('Add photo'));
    await tester.waitFor(find.textContaining('1 photo added.'));
    final photos = (await tester.runAsync(services.progress.photos))!;
    expect(photos.single.takenAt, DateTime(2027, 3, 2, 12));
  });

  inEveryLook('one photo', (tester, look) async {
    final services = await tester.openPal(
      () => demo(now: now, photoMonths: 3, profile: look.person),
    );
    await tester.tap(find.text('Progress'));
    await tester.work(8);
    final photos = (await tester.runAsync(services.progress.photos))!;
    tester
        .element(find.text('Lifts'))
        .push('/progress/photo/${photos.first.id}');
    await tester.work(8);
    await tester.shot('photo');
    await tester.tap(find.text('Date, pose'));
    await tester.work(12);
    await tester.shot('photo_details');
    await tester.go(find.text('Side'));
    await tester.go(find.text('Save'));
    await tester.tap(find.text('Delete'));
    await tester.work();
    await tester.shot('photo_delete');
    await tester.tap(find.text('Delete').last);
    await tester.work();
    expect(
      await tester.runAsync(services.progress.photos),
      hasLength(photos.length - 1),
    );
  });

  testWidgets('an iPhone says nothing about Android', (tester) async {
    await tester.openPal(() async {
      final services = await demo(now: now, photoMonths: 3);
      await services.photos.folder.delete(recursive: true);
      return services;
    });
    await tester.tap(find.text('Progress'));
    await tester.work(8);
    expect(find.textContaining('did not come along'), findsOne);
    expect(find.textContaining('Android'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  inEveryLook('photos that did not come along', (tester, look) async {
    final services = await tester.openPal(() async {
      final services = await demo(
        now: now,
        photoMonths: 3,
        profile: look.person,
      );
      // What a new Android phone holds after Google's own restore.
      await services.photos.folder.delete(recursive: true);
      return services;
    });
    await tester.tap(find.text('Progress'));
    await tester.work(8);
    await tester.shot('photos_lost');
    expect(find.byType(BeforeAfter), findsNothing);
    await tester.tap(find.text('Forget them'));
    await tester.work();
    await tester.tap(find.text('Forget'));
    await tester.work(8);
    expect(find.text('Forget them'), findsNothing);
    await tester.reach(find.text('Take your first photos'));
    expect(await tester.runAsync(services.progress.photos), isEmpty);
  });
}
