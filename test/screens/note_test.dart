import 'package:flutter_test/flutter_test.dart';
import 'package:pal_app/models/profile.dart';
import 'package:pal_app/services/vision/recognition_api.dart';

import 'demo.dart';
import 'fake_camera.dart';
import 'shots.dart';

/// Notes stay for some seconds. Until then the button that someone wants to
/// press next must not be behind one.
void main() {
  setUpAll(loadFonts);

  inEveryLook('a note while choosing days', (tester, look) async {
    await tester.openPal(
      () => demo(
        now: now,
        onboarded: false,
        profile: Profile(appearance: look.appearance),
      ),
    );
    await tester.go(find.textContaining('18 or older'));
    await tester.go(find.text('Continue'));
    await tester.go(find.text('Continue'));
    await tester.go(find.text('Regular'));
    await tester.go(find.text('Continue'));
    await tester.go(find.text('Continue'));
    for (final day in ['Wed', 'Sat', 'Sun']) {
      await tester.go(find.text(day));
    }
    expect(find.textContaining('Keep one day free'), findsOneWidget);
    expect(find.text('Continue').hitTestable(), findsOneWidget);
    await tester.shot('note_setup');
  });

  inEveryLook('a note during a workout', (tester, look) async {
    await tester.openPal(() => demo(now: now, weeks: 4, profile: look.person));
    await tester.go(find.text('Start workout'));
    await tester.go(find.text('Done').last);
    await tester.go(find.text('Swap'));
    expect(find.textContaining('You already did sets'), findsOneWidget);
    expect(find.text('Done').hitTestable(), findsOneWidget);
    await tester.shot('note_workout');
  });

  inEveryLook('a note while taking a photo', (tester, look) async {
    final camera = await FakeCamera.use(const PulldownScene());
    camera.stuck = true;
    final api = FakeApi(
      scan: const ScanResult(ScanMatch.sure, ['lat_pulldown']),
    );
    await tester.openPal(() => demo(now: now, api: api, profile: look.person));
    await tester.tap(find.bySemanticsLabel('Scan equipment'));
    await tester.work();
    await tester.go(find.text('Agree and scan'));
    final shutter = find.bySemanticsLabel('Scan').hitTestable();
    await tester.tap(shutter);
    await tester.waitFor(find.textContaining('did not take a picture'));
    expect(shutter, findsOneWidget);
    await tester.shot('note_scan');
    camera.stuck = false;
    await tester.tap(shutter);
    await tester.waitFor(find.text('Yes, show me how'));
    expect(find.textContaining('did not take a picture'), findsNothing);
    await tester.tap(find.byTooltip('Close'));
    await tester.work();

    camera.stuck = true;
    await tester.tap(find.text('Progress'));
    await tester.work();
    await tester.go(find.text('Take photos'));
    await tester.tap(find.text('10 seconds'));
    await tester.work();
    final take = find.bySemanticsLabel('Take photo').hitTestable();
    await tester.tap(take);
    await tester.waitFor(find.textContaining('did not take a picture'));
    expect(take, findsOneWidget);
    await tester.shot('note_camera');
  });
}
