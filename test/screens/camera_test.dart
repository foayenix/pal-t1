import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pal_app/features/camera/pal_camera.dart';

import 'demo.dart';
import 'fake_camera.dart';
import 'shots.dart';

void main() {
  setUpAll(loadFonts);

  inEveryLook('take three photos', (tester, look) async {
    Future<void> seconds(int count) async {
      for (var i = 0; i < count; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
    }

    await FakeCamera.use(MannequinScene(whiteWall: look == Look.dark));
    final services = await tester.openPal(
      () => demo(now: now, profile: look.person),
    );
    // What a real camera leaves behind.
    final copy = File('${services.cache.path}/CAP1.jpg')..createSync();
    await tester.tap(find.text('Progress'));
    await tester.work();
    await tester.go(find.text('Take photos'));
    await tester.shot('camera');
    await tester.tap(find.bySemanticsLabel('Take photo'));
    await seconds(2);
    await tester.shot('camera_countdown');
    await seconds(8);
    await tester.work(12);
    await tester.shot('camera_turn');
    await seconds(6);
    await tester.work(12);
    await seconds(6);
    await tester.waitFor(find.text('Save 3 photos'));
    await tester.shot('camera_review');
    await tester.tap(find.byTooltip('Close'));
    await tester.work();
    await tester.shot('camera_leave');
    await tester.tap(find.text('Cancel'));
    await tester.work();
    await tester.go(find.text('Save 3 photos'));
    await tester.waitFor(find.text('Lifts'));
    await tester.work(12);
    await tester.shot('camera_saved');

    expect(await tester.runAsync(services.progress.photos), hasLength(3));
    expect(copy.existsSync(), isFalse);
  });

  inEveryLook('photos without the camera', (tester, look) async {
    await FakeCamera.use(const PulldownScene(), problem: 'CameraAccessDenied');
    await tester.openPal(() => demo(now: now, profile: look.person));
    await tester.tap(find.text('Progress'));
    await tester.work();
    await tester.go(find.text('Take photos'));
    await tester.waitFor(find.textContaining('Allow it in your phone'));
    // Only the scanner has a button for that.
    expect(find.textContaining('pick a photo'), findsNothing);
    await tester.shot('camera_denied');
  });

  testWidgets('a lens without a flash takes photos too', (tester) async {
    (await FakeCamera.use(const PulldownScene())).flash = false;
    await tester.runAsync(() async {
      final camera = PalCamera(lens: CameraLensDirection.front);
      while (camera.status == CameraStatus.starting) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(await camera.take(), isNotNull);
      camera.dispose();
    });
  });
}
