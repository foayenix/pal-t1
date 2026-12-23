import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pal_app/models/check_in.dart';
import 'package:pal_app/models/muscle.dart';
import 'package:pal_app/services/vision/recognition_api.dart';

import 'demo.dart';
import 'fake_camera.dart';
import 'shots.dart';

void main() {
  setUpAll(loadFonts);

  inEveryLook('compare, then change the plan', (tester, look) async {
    await FakeCamera.use(const MannequinScene(growth: 1));
    final services = await tester.openPal(
      () => demo(
        now: now,
        weeks: 20,
        photoMonths: 5,
        profile: look.person,
        api: FakeApi(
          review: const PhotoReview(
            comparable: true,
            tip: '',
            changes: {
              MuscleGroup.chest: Change.more,
              MuscleGroup.back: Change.more,
              MuscleGroup.shoulders: Change.same,
              MuscleGroup.arms: Change.same,
              MuscleGroup.legs: Change.more,
              MuscleGroup.core: Change.unsure,
            },
          ),
        ),
      ),
    );
    Future<int> sets() async =>
        (await tester.runAsync(services.plans.active))!.days
            .expand((day) => day.items)
            .fold<int>(0, (sum, item) => sum + item.sets);
    final before = await sets();

    await tester.tap(find.text('Progress'));
    await tester.work(8);
    await tester.go(find.text('Take photos'));
    await tester.shot('camera_last_photo');
    await tester.tap(find.byTooltip('Close'));
    await tester.work();
    await tester.go(find.textContaining('Compare '));
    await tester.work(8);
    await tester.shot('compare');
    await tester.go(find.text('Hard to tell'));
    await tester.work(15);
    await tester.tap(find.byType(BackButton));
    await tester.work();
    await tester.go(find.text('Let AI fill this in first'));
    await tester.shot('compare_consent');
    await tester.go(find.text('Agree and compare'));
    await tester.waitFor(find.text('See what it means'));
    await tester.shot('compare_filled');
    await tester.go(find.text('See what it means'));
    await tester.work(8);
    await tester.shot('check_in');
    await tester.go(find.textContaining('Add '));
    await tester.work(8);
    await tester.shot('check_in_accepted');

    expect(await sets(), greaterThan(before));
  });
}
