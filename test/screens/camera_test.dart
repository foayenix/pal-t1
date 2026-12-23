import 'package:flutter_test/flutter_test.dart';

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

    await FakeCamera.use(const MannequinScene());
    final services = await tester.openPal(
      () => demo(now: now, profile: look.person),
    );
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
    await tester.go(find.text('Save 3 photos'));
    await tester.waitFor(find.text('Lifts'));
    await tester.work(12);
    await tester.shot('camera_saved');

    expect(await tester.runAsync(services.progress.photos), hasLength(3));
  });
}
